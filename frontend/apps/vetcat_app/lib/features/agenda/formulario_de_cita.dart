import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../propietarios/pantallas_de_propietarios.dart';
import '../propietarios/repositorio_de_propietarios.dart';
import 'estilo_de_cita.dart';
import 'repositorio_de_agenda.dart';
import 'repositorio_de_nueva_cita.dart';
import 'repositorio_de_solicitudes.dart';

/// Duraciones que ofrece el formulario, en minutos (el contrato admite 1 a 1440).
const duracionesDeCita = [15, 30, 45, 60];

/// En 409 y 422 el mensaje del sobre es del dominio y se muestra; el resto
/// lleva el texto fijo de su tipo.
String _texto(Object error) => switch (error) {
  ErrorDeApi(
    tipo: TipoDeError.conflicto || TipoDeError.entradaInvalida,
    :final mensaje,
  ) =>
    mensaje,
  _ => textoDeError(error),
};

/// La fecha que viaja a la API: el contrato pide `aaaa-mm-dd`.
String _fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

/// La fecha que se lee en pantalla, como en la ficha y la agenda.
String _fechaCorta(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/'
    '${f.month.toString().padLeft(2, '0')}/${f.year}';

String _hora(DateTime h) =>
    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

/// Nueva cita (AGE-001, AGE-013, AGE-016): se elige mascota, día, duración,
/// tipo (consultorio o domicilio), consultorio, veterinario y dirección si es
/// a domicilio, y la app muestra solo las franjas que el backend dice libres.
/// El backend vuelve a validar al crear: si otra persona tomó la franja
/// responde 409 y se piden las franjas de nuevo.
///
/// Con [original] reprograma esa cita (AGE-006): la mascota queda fija, el
/// resto parte de lo que ya tenía y al guardar nace una cita nueva.
class FormularioDeCita extends ConsumerStatefulWidget {
  const FormularioDeCita({this.original, super.key});

  final CitaResponse? original;

  @override
  ConsumerState<FormularioDeCita> createState() => _Estado();
}

class _Estado extends ConsumerState<FormularioDeCita> {
  final _busqueda = TextEditingController();
  final _motivo = TextEditingController();
  final _direccion = TextEditingController();

  MascotaResponse? _mascota;
  List<MascotaResponse>? _resultados;
  late DateTime _fecha = _fechaInicial();
  late int _duracion = _duracionInicial();
  late int? _consultorioId = widget.original?.consultorioId;
  late int? _veterinarioId = widget.original?.veterinarioId;
  late TipoDeCitaRequest _tipo = widget.original?.tipo == TipoDeCita.domicilio
      ? TipoDeCitaRequest.domicilio
      : TipoDeCitaRequest.consultorio;

  List<FranjaDisponible>? _franjas;
  FranjaDisponible? _franja;
  bool _cargandoFranjas = false;
  bool _guardando = false;
  String? _error;

  /// Cada consulta de franjas lleva un número: una respuesta vieja no pisa a
  /// una más reciente.
  int _consulta = 0;

  static DateTime _soloFecha(DateTime f) => DateTime(f.year, f.month, f.day);

  bool get _reprograma => widget.original != null;

  /// El plan manda: sin `visitas_domicilio` nunca se envía una cita a
  /// domicilio, aunque la original lo fuera (el backend la rechaza igual).
  TipoDeCitaRequest get _tipoEfectivo =>
      _tipo == TipoDeCitaRequest.domicilio && ref.read(visitasDomicilioProvider)
      ? TipoDeCitaRequest.domicilio
      : TipoDeCitaRequest.consultorio;

  /// El día de la cita original, o hoy si ya pasó.
  DateTime _fechaInicial() {
    final hoy = _soloFecha(ref.read(ahoraProvider));
    final original = widget.original;
    if (original == null) return hoy;
    final dia = _soloFecha(original.inicio);
    return dia.isBefore(hoy) ? hoy : dia;
  }

  int _duracionInicial() {
    final original = widget.original;
    if (original == null) return 30;
    return original.fin.difference(original.inicio).inMinutes;
  }

  @override
  void initState() {
    super.initState();
    _motivo.text = widget.original?.motivo ?? '';
    _direccion.text = widget.original?.direccion ?? '';
    // Con consultorio y veterinario de partida ya se pueden pedir las franjas.
    if (_reprograma) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cargarFranjas();
      });
    }
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _motivo.dispose();
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final texto = _busqueda.text.trim();
    if (texto.length < 3) {
      setState(() => _error = 'Escribe al menos 3 letras para buscar.');
      return;
    }
    setState(() => _error = null);
    try {
      final pagina = await ref
          .read(repositorioDePropietariosProvider)
          .buscar(texto);
      if (!mounted) return;
      setState(
        () => _resultados = [
          for (final r in pagina.contenido)
            if (r.mascota != null && r.mascota!.activo) r.mascota!,
        ],
      );
    } on Object catch (e) {
      if (mounted) setState(() => _error = _texto(e));
    }
  }

  Future<void> _elegirFecha() async {
    final hoy = _soloFecha(ref.read(ahoraProvider));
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

  /// Pide las franjas cuando ya están los cuatro datos que las definen.
  Future<void> _cargarFranjas({bool conservarError = false}) async {
    final consultorio = _consultorioId;
    final veterinario = _veterinarioId;
    final numero = ++_consulta;
    setState(() {
      _franja = null;
      _franjas = null;
    });
    if (consultorio == null || veterinario == null) return;
    setState(() {
      _cargandoFranjas = true;
      if (!conservarError) _error = null;
    });
    try {
      final franjas = await ref
          .read(repositorioDeNuevaCitaProvider)
          .franjas(
            fecha: _fechaIso(_fecha),
            veterinarioId: veterinario,
            consultorioId: consultorio,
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

  Future<void> _crear() async {
    final mascotaId = widget.original?.mascotaId ?? _mascota?.id;
    final franja = _franja;
    final veterinario = _veterinarioId;
    if (mascotaId == null || franja == null || veterinario == null) return;
    final tipo = _tipoEfectivo;
    final esDomicilio = tipo == TipoDeCitaRequest.domicilio;
    final direccion = _direccion.text.trim();
    if (esDomicilio && direccion.isEmpty) {
      setState(() => _error = 'Escribe la dirección de la cita a domicilio.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final motivo = _motivo.text.trim();
    try {
      final datos = CitaRequest(
        mascotaId: mascotaId,
        veterinarioId: veterinario,
        tipo: tipo,
        // En domicilio el consultorio solo sirvió para calcular las franjas.
        consultorioId: esDomicilio ? null : _consultorioId,
        direccion: esDomicilio ? direccion : null,
        inicio: franja.inicioTexto,
        duracionMinutos: _duracion,
        motivo: motivo.isEmpty ? null : motivo,
      );
      final repositorio = ref.read(repositorioDeNuevaCitaProvider);
      final original = widget.original;
      if (original == null) {
        await repositorio.crear(datos);
      } else {
        await repositorio.reprogramar(original.id, datos);
      }
      // La reprogramada nace pendiente: también cambia la bandeja.
      ref
        ..invalidate(agendaProvider)
        ..invalidate(solicitudesPendientesProvider);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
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
    final consultorios = ref.watch(consultoriosProvider);
    final veterinarios = ref.watch(veterinariosProvider);
    final permiteDomicilio = ref.watch(visitasDomicilioProvider);
    final tipo = permiteDomicilio ? _tipo : TipoDeCitaRequest.consultorio;
    final esDomicilio = tipo == TipoDeCitaRequest.domicilio;
    return Scaffold(
      appBar: AppBar(
        title: Text(_reprograma ? 'Reprogramar cita' : 'Nueva cita'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        children: [
          _seccionMascota(context),
          const SizedBox(height: VetcatEspaciado.l),
          if (permiteDomicilio) ...[
            Text('Tipo de cita', style: Theme.of(context).textTheme.titleSmall),
            SegmentedButton<TipoDeCitaRequest>(
              segments: const [
                ButtonSegment(
                  value: TipoDeCitaRequest.consultorio,
                  label: Text('Consultorio'),
                  icon: Icon(Icons.local_hospital_outlined),
                ),
                ButtonSegment(
                  value: TipoDeCitaRequest.domicilio,
                  label: Text('Domicilio'),
                  icon: Icon(Icons.home_outlined),
                ),
              ],
              selected: {tipo},
              onSelectionChanged: (elegido) {
                setState(() => _tipo = elegido.first);
                _cargarFranjas();
              },
            ),
            const SizedBox(height: VetcatEspaciado.l),
          ] else if (widget.original?.tipo == TipoDeCita.domicilio) ...[
            Text(
              'El plan de la clínica no incluye visitas a domicilio: '
              'esta cita se reprogramará en consultorio.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: VetcatEspaciado.m),
          ],
          Text('Día', style: Theme.of(context).textTheme.titleSmall),
          OutlinedButton.icon(
            onPressed: _elegirFecha,
            icon: const Icon(Icons.event),
            label: Text(_fechaCorta(_fecha)),
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Text('Duración', style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: VetcatEspaciado.s,
            children: [
              // La duración de la cita original se conserva aunque no sea de
              // las habituales.
              for (final minutos in {
                ...duracionesDeCita,
                _duracion,
              }.toList()..sort())
                ChoiceChip(
                  label: Text('$minutos min'),
                  selected: _duracion == minutos,
                  onSelected: (_) {
                    setState(() => _duracion = minutos);
                    _cargarFranjas();
                  },
                ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          _selector<ConsultorioResponse>(
            etiqueta: esDomicilio
                ? 'Consultorio base para la agenda'
                : 'Consultorio',
            ayuda: esDomicilio
                ? 'Se usa para calcular la agenda; la cita se atiende '
                      'en la dirección.'
                : null,
            datos: consultorios,
            valor: _consultorioId,
            id: (c) => c.id,
            nombre: (c) => c.nombre,
            alElegir: (id) {
              setState(() => _consultorioId = id);
              _cargarFranjas();
            },
          ),
          const SizedBox(height: VetcatEspaciado.m),
          _selector<VeterinarioResponse>(
            etiqueta: 'Veterinario',
            datos: veterinarios,
            valor: _veterinarioId,
            id: (v) => v.id,
            nombre: (v) => nombreDeVeterinario(v.id, v.nombre),
            alElegir: (id) {
              setState(() => _veterinarioId = id);
              _cargarFranjas();
            },
          ),
          if (esDomicilio) ...[
            const SizedBox(height: VetcatEspaciado.m),
            TextField(
              controller: _direccion,
              maxLength: 300,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Dirección de la visita',
              ),
            ),
          ],
          const SizedBox(height: VetcatEspaciado.m),
          _seccionFranjas(context, esDomicilio: esDomicilio),
          const SizedBox(height: VetcatEspaciado.m),
          TextField(
            controller: _motivo,
            maxLength: 500,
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
                (!_reprograma && _mascota == null) ||
                    _franja == null ||
                    _guardando ||
                    (esDomicilio && _direccion.text.trim().isEmpty)
                ? null
                : _crear,
            child: Text(
              _guardando
                  ? 'Guardando…'
                  : _reprograma
                  ? 'Reprogramar'
                  : 'Crear cita',
            ),
          ),
        ],
      ),
    );
  }

  Widget _seccionMascota(BuildContext context) {
    final original = widget.original;
    if (original != null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(original.mascotaEtiqueta),
        subtitle: original.propietarioNombre == null
            ? null
            : Text(original.propietarioNombre!),
      );
    }
    final mascota = _mascota;
    if (mascota != null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(mascota.nombre),
        subtitle: Text(mascota.especie.etiqueta),
        trailing: TextButton(
          onPressed: () => setState(() {
            _mascota = null;
            _resultados = null;
          }),
          child: const Text('Cambiar'),
        ),
      );
    }
    final resultados = _resultados;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _busqueda,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _buscar(),
          decoration: InputDecoration(
            labelText: 'Mascota o propietario',
            suffixIcon: IconButton(
              tooltip: 'Buscar',
              onPressed: _buscar,
              icon: const Icon(Icons.search),
            ),
          ),
        ),
        if (resultados != null && resultados.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: VetcatEspaciado.s),
            child: Text('Sin mascotas con ese texto.'),
          ),
        for (final m in resultados ?? const <MascotaResponse>[])
          ListTile(
            title: Text(m.nombre),
            subtitle: Text(m.especie.etiqueta),
            onTap: () => setState(() => _mascota = m),
          ),
      ],
    );
  }

  Widget _selector<T>({
    required String etiqueta,
    String? ayuda,
    required AsyncValue<List<T>> datos,
    required int? valor,
    required int Function(T) id,
    required String Function(T) nombre,
    required void Function(int?) alElegir,
  }) => datos.when(
    loading: () => const LinearProgressIndicator(),
    error: (e, _) => Text('$etiqueta: ${_texto(e)}'),
    data: (lista) {
      // Si lo que traía la cita ya no está disponible (consultorio dado de
      // baja, veterinario ausente) se pide elegir otro.
      final existe = lista.any((e) => id(e) == valor);
      if (valor != null && !existe) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) alElegir(null);
        });
      }
      return DropdownButtonFormField<int>(
        initialValue: existe ? valor : null,
        decoration: InputDecoration(labelText: etiqueta, helperText: ayuda),
        items: [
          for (final e in lista)
            DropdownMenuItem(value: id(e), child: Text(nombre(e))),
        ],
        onChanged: alElegir,
      );
    },
  );

  Widget _seccionFranjas(BuildContext context, {required bool esDomicilio}) {
    final franjas = _franjas;
    final titulo = Text(
      'Horarios libres',
      style: Theme.of(context).textTheme.titleSmall,
    );
    if (_cargandoFranjas) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [titulo, const LinearProgressIndicator()],
      );
    }
    if (franjas == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titulo,
          Text(
            esDomicilio
                ? 'Elige el consultorio base y el veterinario para ver los '
                      'horarios.'
                : 'Elige consultorio y veterinario para ver los horarios.',
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titulo,
        if (franjas.isEmpty)
          const Text('No hay horarios libres ese día.')
        else
          Wrap(
            spacing: VetcatEspaciado.s,
            children: [
              for (final f in franjas)
                ChoiceChip(
                  label: Text(_hora(f.inicio)),
                  selected: _franja?.inicioTexto == f.inicioTexto,
                  onSelected: (_) => setState(() => _franja = f),
                ),
            ],
          ),
      ],
    );
  }
}
