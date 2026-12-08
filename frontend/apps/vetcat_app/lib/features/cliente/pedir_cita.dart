import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../agenda/repositorio_de_agenda.dart';
import 'modelos_de_pedir_cita.dart';
import 'repositorio_del_portal.dart';
import 'textos_del_portal.dart';

/// El cliente no elige duración: el portal ofrece franjas de media hora.
const _duracion = 30;

/// En 409 y 422 el mensaje del sobre es del dominio (franja tomada, límite de
/// solicitudes) y se muestra; el resto lleva el texto fijo del portal.
String _texto(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDelPortal(error),
};

String _fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

/// Abre «Pedir cita» sobre el navegador raíz, fuera de la barra del portal, y
/// avisa si la solicitud se envió. La lista de citas se vuelve a pedir para que
/// aparezca la pendiente. Lo usan «Mis citas» y el inicio.
Future<void> abrirPedirCita(BuildContext context, WidgetRef ref) async {
  final enviada = await Navigator.of(
    context,
    rootNavigator: true,
  ).push<bool>(MaterialPageRoute(builder: (_) => const PantallaPedirCita()));
  if (enviada != true || !context.mounted) return;
  ref.invalidate(misCitasProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Solicitud enviada. La clínica la confirmará.'),
    ),
  );
}

/// «Pedir cita» del cliente (AGE-017): mascota, veterinario, día y una franja
/// que el backend dice libre. La cita nace pendiente y la confirma la clínica.
/// Devuelve `true` al cerrar si la solicitud se envió.
class PantallaPedirCita extends ConsumerStatefulWidget {
  const PantallaPedirCita({super.key});

  @override
  ConsumerState<PantallaPedirCita> createState() => _Estado();
}

class _Estado extends ConsumerState<PantallaPedirCita> {
  final _motivo = TextEditingController();

  int? _mascotaId;
  int? _veterinarioId;
  late DateTime _fecha = _hoy();
  List<FranjaDelPortal>? _franjas;
  FranjaDelPortal? _franja;
  bool _cargandoFranjas = false;
  bool _enviando = false;
  String? _error;

  /// Ignora respuestas de franjas que llegan después de cambiar la elección.
  int _consulta = 0;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  DateTime _hoy() {
    final ahora = ref.read(relojProvider)();
    return DateTime(ahora.year, ahora.month, ahora.day);
  }

  Future<void> _elegirFecha() async {
    final hoy = _hoy();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
    );
    if (elegida == null || !mounted) return;
    setState(() => _fecha = elegida);
    await _cargarFranjas();
  }

  Future<void> _cargarFranjas({bool conservarError = false}) async {
    final veterinario = _veterinarioId;
    final numero = ++_consulta;
    setState(() {
      _franja = null;
      _franjas = null;
      if (!conservarError) _error = null;
      _cargandoFranjas = veterinario != null;
    });
    if (veterinario == null) return;
    try {
      final franjas = await ref
          .read(repositorioDelPortalProvider)
          .disponibilidad(
            fecha: _fechaIso(_fecha),
            veterinarioId: veterinario,
            duracionMinutos: _duracion,
          );
      if (!mounted || numero != _consulta) return;
      setState(() {
        _franjas = franjas;
        _cargandoFranjas = false;
      });
    } on Object catch (e) {
      if (!mounted || numero != _consulta) return;
      setState(() {
        _cargandoFranjas = false;
        _error = _texto(e);
      });
    }
  }

  Future<void> _enviar() async {
    final mascota = _mascotaId;
    final veterinario = _veterinarioId;
    final franja = _franja;
    if (_enviando || mascota == null || veterinario == null || franja == null) {
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    final motivo = _motivo.text.trim();
    try {
      await ref
          .read(repositorioDelPortalProvider)
          .solicitarCita(
            CitaRequest(
              mascotaId: mascota,
              veterinarioId: veterinario,
              consultorioId: franja.consultorioId,
              inicio: franja.inicioTexto,
              duracionMinutos: _duracion,
              motivo: motivo.isEmpty ? null : motivo,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = _texto(e);
      });
      // Otra persona pudo tomar la franja: se muestran las que quedan.
      if (e is ErrorDeApi && e.tipo == TipoDeError.conflicto) {
        await _cargarFranjas(conservarError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mascotas = ref.watch(misMascotasProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Pedir cita')),
      body: mascotas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VetcatMensaje(
          textoDelPortal(e),
          alReintentar: () => ref.invalidate(misMascotasProvider),
        ),
        data: (lista) => lista.isEmpty
            ? const VetcatMensaje(mensajeSinMascotas)
            : _formulario(context, lista),
      ),
    );
  }

  Widget _formulario(BuildContext context, List<MascotaPortalResponse> lista) {
    final titulo = Theme.of(context).textTheme.titleSmall;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _mascotaId,
            decoration: const InputDecoration(labelText: 'Mascota'),
            items: [
              for (final m in lista)
                DropdownMenuItem(value: m.id, child: Text(m.nombre)),
            ],
            onChanged: _enviando
                ? null
                : (id) => setState(() {
                    _mascotaId = id;
                    _error = null;
                  }),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          _selectorDeVeterinario(),
          const SizedBox(height: VetcatEspaciado.m),
          Text('Día', style: titulo),
          OutlinedButton.icon(
            onPressed: _enviando ? null : _elegirFecha,
            icon: const Icon(Icons.event),
            label: Text(dia(_fecha)),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Text('Horario', style: titulo),
          _seccionFranjas(context),
          const SizedBox(height: VetcatEspaciado.m),
          TextField(
            controller: _motivo,
            maxLength: 500,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.s),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: VetcatEspaciado.m),
          FilledButton(
            onPressed:
                _mascotaId == null ||
                    _veterinarioId == null ||
                    _franja == null ||
                    _enviando
                ? null
                : _enviar,
            child: Text(_enviando ? 'Enviando…' : 'Enviar solicitud'),
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Text(
            'La clínica confirmará la cita; mientras tanto queda pendiente.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _selectorDeVeterinario() {
    final veterinarios = ref.watch(veterinariosDelPortalProvider);
    return veterinarios.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => VetcatMensaje(
        textoDelPortal(e),
        alReintentar: () => ref.invalidate(veterinariosDelPortalProvider),
      ),
      data: (lista) => lista.isEmpty
          ? const Text(
              'La clínica no tiene veterinarios disponibles por ahora.',
            )
          : DropdownButtonFormField<int>(
              initialValue: _veterinarioId,
              decoration: const InputDecoration(labelText: 'Veterinario'),
              items: [
                for (final v in lista)
                  DropdownMenuItem(value: v.id, child: Text(v.etiqueta)),
              ],
              onChanged: _enviando
                  ? null
                  : (id) {
                      setState(() => _veterinarioId = id);
                      _cargarFranjas();
                    },
            ),
    );
  }

  Widget _seccionFranjas(BuildContext context) {
    if (_veterinarioId == null) {
      return const Text('Elige un veterinario para ver sus horarios libres.');
    }
    if (_cargandoFranjas) return const LinearProgressIndicator();
    final franjas = _franjas;
    if (franjas == null) return const SizedBox.shrink();
    if (franjas.isEmpty) {
      return const Text(
        'No hay horarios libres ese día. Prueba con otro día u otro '
        'veterinario.',
      );
    }
    return Wrap(
      spacing: VetcatEspaciado.s,
      runSpacing: VetcatEspaciado.s,
      children: [
        for (final f in franjas)
          ChoiceChip(
            label: Text(hora(f.inicio)),
            selected: identical(_franja, f),
            onSelected: _enviando
                ? null
                : (_) => setState(() {
                    _franja = f;
                    _error = null;
                  }),
          ),
      ],
    );
  }
}
