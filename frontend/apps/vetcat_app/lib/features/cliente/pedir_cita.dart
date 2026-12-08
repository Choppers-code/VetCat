import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import '../agenda/repositorio_de_agenda.dart' show ahoraProvider;
import '../sesion/controlador_de_clinica.dart';
import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

/// Duración de la cita que se pide desde el portal, en minutos. Es la misma
/// con la que se piden las franjas y con la que se envía la solicitud.
const duracionDeCitaDelPortal = 30;

String _dos(int n) => n.toString().padLeft(2, '0');

/// `aaaa-mm-dd`: el formato del parámetro `fecha` del contrato.
String _fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-${_dos(f.month)}-${_dos(f.day)}';

String _fechaVisible(DateTime f) => '${_dos(f.day)}/${_dos(f.month)}/${f.year}';

/// La hora de pared de la clínica, tal como la lee [HoraDeClinica].
String _hora(DateTime h) => '${_dos(h.hour)}:${_dos(h.minute)}';

DateTime _soloDia(DateTime f) => DateTime(f.year, f.month, f.day);

/// En 409 y 422 el mensaje del sobre es del dominio (3 pendientes, franja
/// ocupada, plan sin portal) y se muestra; el resto lleva el texto fijo de su
/// tipo, como en el resto del portal.
String _textoDeLaSolicitud(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDelPortal(error),
};

/// Botón principal «Pedir cita» del inicio y de «Mis citas». Solo lo ve el
/// rol cliente; aun así el backend decide si puede pedirla.
class BotonPedirCita extends ConsumerWidget {
  const BotonPedirCita({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(
      clinicaProvider.select(
        (e) => e is EnClinica ? e.sesion.roles : const <String>[],
      ),
    );
    if (!roles.contains(ClinicaDelUsuario.rolCliente)) {
      return const SizedBox.shrink();
    }
    return FilledButton.icon(
      onPressed: () => context.push(Rutas.clientePedirCita),
      icon: const Icon(Icons.add),
      label: const Text('Pedir cita'),
    );
  }
}

/// Pedir cita desde el portal (AGE-017, AGE-018): mascota vinculada,
/// veterinario, día, franja libre y motivo. El cliente no elige consultorio:
/// se manda el de la franja y la hora tal como la dio el backend, en la zona
/// de la clínica. La cita nace PENDIENTE.
class PantallaPedirCita extends ConsumerStatefulWidget {
  const PantallaPedirCita({super.key});

  @override
  ConsumerState<PantallaPedirCita> createState() => _Estado();
}

class _Estado extends ConsumerState<PantallaPedirCita> {
  final _motivo = TextEditingController();

  int? _mascotaId;
  int? _veterinarioId;
  late DateTime _fecha;
  FranjaPortalResponse? _franja;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fecha = _soloDia(ref.read(ahoraProvider));
  }

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  /// Clave de las franjas que se están mostrando; `null` hasta elegir
  /// veterinario.
  ConsultaDeFranjas? get _consulta {
    final veterinario = _veterinarioId;
    if (veterinario == null) return null;
    return (
      fecha: _fechaIso(_fecha),
      veterinarioId: veterinario,
      duracionMinutos: duracionDeCitaDelPortal,
    );
  }

  Future<void> _elegirFecha() async {
    final hoy = _soloDia(ref.read(ahoraProvider));
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha.isBefore(hoy) ? hoy : _fecha,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _fecha = _soloDia(elegida);
      _franja = null;
    });
  }

  Future<void> _enviar() async {
    final mascota = _mascotaId;
    final veterinario = _veterinarioId;
    final franja = _franja;
    if (mascota == null || veterinario == null || franja == null) return;
    final mensajes = ScaffoldMessenger.of(context);
    final motivo = _motivo.text.trim();
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ref
          .read(repositorioDelPortalProvider)
          .solicitarCita(
            CitaRequest(
              mascotaId: mascota,
              veterinarioId: veterinario,
              consultorioId: franja.consultorioId,
              inicio: franja.inicioTexto,
              duracionMinutos: duracionDeCitaDelPortal,
              motivo: motivo.isEmpty ? null : motivo,
            ),
          );
      // Nace PENDIENTE: cambian las dos listas de «Mis citas».
      ref
        ..invalidate(misCitasProvider(true))
        ..invalidate(misCitasProvider(false));
      if (!mounted) return;
      mensajes.showSnackBar(
        const SnackBar(
          content: Text('Solicitud enviada. La clínica te confirmará la cita.'),
        ),
      );
      context.go(Rutas.clienteCitas);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = _textoDeLaSolicitud(e);
      });
      // Otra persona pudo tomar la franja: se piden las que quedan.
      if (e is ErrorDeApi && e.tipo == TipoDeError.conflicto) {
        final consulta = _consulta;
        if (consulta != null) {
          ref.invalidate(franjasDelPortalProvider(consulta));
        }
        setState(() => _franja = null);
      }
    }
  }

  Widget _titulo(ThemeData tema, String texto) => Padding(
    padding: const EdgeInsets.only(bottom: VetcatEspaciado.s),
    child: Text(texto, style: tema.textTheme.titleMedium),
  );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final mascotas = ref.watch(misMascotasProvider);
    final veterinarios = ref.watch(veterinariosDelPortalProvider);
    final consulta = _consulta;
    final franjas = consulta == null
        ? null
        : ref.watch(franjasDelPortalProvider(consulta));
    final puedeEnviar =
        _mascotaId != null &&
        _veterinarioId != null &&
        _franja != null &&
        !_enviando;
    return ListView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      children: [
        const Align(alignment: Alignment.centerLeft, child: BackButton()),
        Text('Pedir cita', style: tema.textTheme.headlineMedium),
        const SizedBox(height: VetcatEspaciado.xs),
        Text(
          'Elige mascota, veterinario y horario. La cita queda pendiente '
          'hasta que la clínica la confirme.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: VetcatColores.textoSecundario,
          ),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        _titulo(tema, 'Mascota'),
        mascotas.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => VetcatMensaje(
            textoDelPortal(e),
            alReintentar: () => ref.invalidate(misMascotasProvider),
          ),
          data: (lista) => lista.isEmpty
              ? const Text(mensajeSinMascotas)
              : DropdownButtonFormField<int>(
                  initialValue: _mascotaId,
                  decoration: const InputDecoration(
                    labelText: '¿Para cuál mascota?',
                  ),
                  items: [
                    for (final m in lista)
                      DropdownMenuItem(value: m.id, child: Text(m.nombre)),
                  ],
                  onChanged: (id) => setState(() => _mascotaId = id),
                ),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        _titulo(tema, 'Veterinario'),
        veterinarios.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => VetcatMensaje(
            textoDelPortal(e),
            alReintentar: () => ref.invalidate(veterinariosDelPortalProvider),
          ),
          data: (lista) => lista.isEmpty
              ? const Text('No hay veterinarios disponibles en esta clínica.')
              : DropdownButtonFormField<int>(
                  initialValue: _veterinarioId,
                  decoration: const InputDecoration(
                    labelText: '¿Quién te atiende?',
                  ),
                  items: [
                    for (final v in lista)
                      DropdownMenuItem(value: v.id, child: Text(v.etiqueta)),
                  ],
                  onChanged: (id) => setState(() {
                    _veterinarioId = id;
                    _franja = null;
                  }),
                ),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        _titulo(tema, 'Día'),
        OutlinedButton.icon(
          onPressed: _elegirFecha,
          icon: const Icon(Icons.event),
          label: Text(_fechaVisible(_fecha)),
        ),
        const SizedBox(height: VetcatEspaciado.l),
        _titulo(tema, 'Horario'),
        if (franjas == null)
          const Text('Elige veterinario para ver los horarios libres.')
        else
          franjas.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => VetcatMensaje(
              textoDelPortal(e),
              alReintentar: () =>
                  ref.invalidate(franjasDelPortalProvider(consulta!)),
            ),
            data: (lista) => lista.isEmpty
                ? const Text(
                    'No hay horarios libres ese día. '
                    'Elige otro día o veterinario.',
                  )
                : Wrap(
                    spacing: VetcatEspaciado.s,
                    runSpacing: VetcatEspaciado.s,
                    children: [
                      for (final f in lista)
                        ChoiceChip(
                          label: Text(_hora(f.inicio)),
                          selected: _franja?.inicioTexto == f.inicioTexto,
                          onSelected: (_) => setState(() => _franja = f),
                        ),
                    ],
                  ),
          ),
        const SizedBox(height: VetcatEspaciado.l),
        TextField(
          controller: _motivo,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: VetcatEspaciado.s),
            child: Text(
              _error!,
              style: TextStyle(color: tema.colorScheme.error),
            ),
          ),
        const SizedBox(height: VetcatEspaciado.m),
        FilledButton(
          onPressed: puedeEnviar ? _enviar : null,
          child: Text(_enviando ? 'Enviando…' : 'Enviar solicitud'),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        Text(
          'Cada cita dura $duracionDeCitaDelPortal minutos. Queda pendiente '
          'hasta que la clínica la confirme.',
          style: tema.textTheme.bodySmall?.copyWith(
            color: VetcatColores.textoSecundario,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
