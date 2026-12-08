import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_agenda.dart';
import '../../sesion/controlador_de_sesion.dart';
import '../../sesion/credencial.dart';
import 'agenda.dart';

/// Duraciones que ofrece el diálogo, en minutos (el contrato admite 1 a 1440).
const duracionesDeCita = [15, 30, 45, 60];

/// Estados desde los que el backend deja reprogramar (AGE-006).
const estadosReprogramables = {
  EstadoDeCita.pendiente,
  EstadoDeCita.confirmada,
  EstadoDeCita.noAsistio,
};

/// Quién agenda en qué agenda. Un veterinario sin rol de administración ni de
/// recepción en la clínica activa solo agenda en la suya, como exige el
/// backend (`validarAgendaPropia`). Solo decide qué se ofrece.
class PermisoDeAgendar {
  const PermisoDeAgendar({required this.soloLaSuya, this.sujeto});

  factory PermisoDeAgendar.de(EstadoDeSesion estado) {
    if (estado is! ConSesion) {
      return const PermisoDeAgendar(soloLaSuya: true);
    }
    final roles = estado.clinica?.roles ?? const <String>[];
    return PermisoDeAgendar(
      soloLaSuya:
          !roles.contains(rolClinicaAdmin) && !roles.contains(rolRecepcionista),
      sujeto: cargaDelToken(estado.identidad.acceso)?['sub'] as String?,
    );
  }

  final bool soloLaSuya;

  /// `sub` del token: el `keycloakId` del usuario.
  final String? sujeto;

  bool veterinario(Veterinario v) => !soloLaSuya || v.keycloakId == sujeto;

  bool reprogramar(CitaResponse cita) =>
      estadosReprogramables.contains(cita.estado) &&
      (!soloLaSuya || cita.veterinarioKeycloakId == sujeto);
}

final permisoDeAgendarProvider = Provider<PermisoDeAgendar>(
  (ref) => PermisoDeAgendar.de(ref.watch(sesionProvider)),
);

String _fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

/// `AAAA-MM-DD` válido como fecha (sin 2026-02-31), o `null`.
DateTime? leerDia(String texto) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(texto.trim());
  if (m == null) return null;
  final fecha = DateTime.utc(
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
  );
  return _fechaIso(fecha) == texto.trim() ? fecha : null;
}

String _hora(DateTime h) =>
    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

/// Nueva cita (AGE-001, AGE-013): mascota, día, duración, tipo, consultorio,
/// veterinario y una de las franjas que el backend dice libres. El backend
/// vuelve a validar al guardar: si otra persona tomó la franja responde 409 y
/// se piden las franjas otra vez.
///
/// Con [original] reprograma esa cita (AGE-006): la mascota queda fija y el
/// resto parte de lo que tenía. Devuelve `true` si el backend la aceptó.
class DialogoDeCita extends ConsumerStatefulWidget {
  const DialogoDeCita({required this.diaInicial, this.original, super.key});

  /// Día de la agenda abierta; si ya pasó se usa hoy.
  final DateTime diaInicial;
  final CitaResponse? original;

  @override
  ConsumerState<DialogoDeCita> createState() => _Estado();
}

class _Estado extends ConsumerState<DialogoDeCita> {
  final _busqueda = TextEditingController();
  final _dia = TextEditingController();
  final _motivo = TextEditingController();
  final _direccion = TextEditingController();

  MascotaParaCita? _mascota;
  List<MascotaParaCita>? _resultados;
  DateTime? _fecha;
  String? _errorDeDia;
  late int _duracion = _duracionInicial();
  late int? _consultorioId =
      widget.original?.consultorioId ??
      ref.read(filtroDeAgendaProvider).consultorioId;
  late int? _veterinarioId =
      widget.original?.veterinarioId ??
      ref.read(filtroDeAgendaProvider).veterinarioId;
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

  bool get _reprograma => widget.original != null;

  DateTime get _hoy {
    final ahora = horaDePared(ref.read(relojDeAgendaProvider)());
    return DateTime.utc(ahora.year, ahora.month, ahora.day);
  }

  bool get _permiteDomicilio => switch (ref.read(sesionProvider)) {
    ConSesion(:final funciones) => funciones.contains('visitas_domicilio'),
    _ => false,
  };

  /// El plan manda: sin `visitas_domicilio` nunca se envía una cita a
  /// domicilio, aunque la original lo fuera.
  TipoDeCitaRequest get _tipoEfectivo =>
      _permiteDomicilio ? _tipo : TipoDeCitaRequest.consultorio;

  int _duracionInicial() {
    final original = widget.original;
    if (original == null) return 30;
    return original.fin.difference(original.inicio).inMinutes;
  }

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    final base = original == null
        ? widget.diaInicial
        : DateTime.utc(
            original.inicio.year,
            original.inicio.month,
            original.inicio.day,
          );
    _fecha = base.isBefore(_hoy) ? _hoy : base;
    _dia.text = _fechaIso(_fecha!);
    _motivo.text = original?.motivo ?? '';
    _direccion.text = original?.direccion ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarFranjas();
    });
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _dia.dispose();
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
      final resultados = await ref
          .read(repositorioDeAgendaProvider)
          .buscarMascotas(texto);
      if (mounted) setState(() => _resultados = resultados);
    } on Object catch (e) {
      if (mounted) setState(() => _error = mensajeDeError(e));
    }
  }

  void _cambiarDia(String texto) {
    final fecha = leerDia(texto);
    setState(() {
      _errorDeDia = fecha == null
          ? 'Usa AAAA-MM-DD.'
          : fecha.isBefore(_hoy)
          ? 'Elige hoy o un día posterior.'
          : null;
      _fecha = _errorDeDia == null ? fecha : null;
    });
    _cargarFranjas();
  }

  /// Pide las franjas cuando están los cuatro datos que las definen.
  Future<void> _cargarFranjas({bool conservarError = false}) async {
    final numero = ++_consulta;
    setState(() {
      _franja = null;
      _franjas = null;
      _cargandoFranjas = false;
    });
    final fecha = _fecha;
    final consultorio = _consultorioId;
    final veterinario = _veterinarioId;
    if (fecha == null || consultorio == null || veterinario == null) return;
    setState(() {
      _cargandoFranjas = true;
      if (!conservarError) _error = null;
    });
    try {
      final franjas = await ref
          .read(repositorioDeAgendaProvider)
          .franjas(
            fecha: _fechaIso(fecha),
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
        _error = mensajeDeError(e);
      });
    }
  }

  Future<void> _guardar() async {
    final mascotaId = widget.original?.mascotaId ?? _mascota?.mascota.id;
    final franja = _franja;
    final veterinario = _veterinarioId;
    if (mascotaId == null || franja == null || veterinario == null) return;
    final tipo = _tipoEfectivo;
    final esDomicilio = tipo == TipoDeCitaRequest.domicilio;
    final direccion = _direccion.text.trim();
    if (esDomicilio && direccion.isEmpty) {
      setState(() => _error = 'Escribe la dirección de la visita.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final motivo = _motivo.text.trim();
    final datos = CitaRequest(
      mascotaId: mascotaId,
      veterinarioId: veterinario,
      tipo: tipo,
      // A domicilio el consultorio solo sirvió para calcular las franjas.
      consultorioId: esDomicilio ? null : _consultorioId,
      direccion: esDomicilio ? direccion : null,
      inicio: franja.inicioTexto,
      duracionMinutos: _duracion,
      motivo: motivo.isEmpty ? null : motivo,
    );
    try {
      final repositorio = ref.read(repositorioDeAgendaProvider);
      final original = widget.original;
      if (original == null) {
        await repositorio.crear(datos);
      } else {
        await repositorio.reprogramar(original.id, datos);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(e);
      });
      // Otra persona pudo tomar la franja: se muestran las que quedan.
      if (e is ErrorDeApi && e.tipo == TipoDeError.conflicto) {
        await _cargarFranjas(conservarError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final permiteDomicilio = _permiteDomicilio;
    final esDomicilio = _tipoEfectivo == TipoDeCitaRequest.domicilio;
    final permiso = ref.watch(permisoDeAgendarProvider);
    final titulo = Theme.of(context).textTheme.titleSmall;
    final listo =
        (_reprograma || _mascota != null) &&
        _franja != null &&
        !_guardando &&
        (!esDomicilio || _direccion.text.trim().isNotEmpty);
    return AlertDialog(
      title: Text(_reprograma ? 'Reprogramar cita' : 'Nueva cita'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _seccionMascota(),
              const SizedBox(height: VetcatEspaciado.m),
              if (permiteDomicilio) ...[
                Text('Tipo de cita', style: titulo),
                const SizedBox(height: VetcatEspaciado.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 300,
                    child: SegmentedButton<TipoDeCitaRequest>(
                      segments: const [
                        ButtonSegment(
                          value: TipoDeCitaRequest.consultorio,
                          label: Text('Consultorio'),
                        ),
                        ButtonSegment(
                          value: TipoDeCitaRequest.domicilio,
                          label: Text('Domicilio'),
                        ),
                      ],
                      selected: {_tipo},
                      onSelectionChanged: (elegido) =>
                          setState(() => _tipo = elegido.first),
                    ),
                  ),
                ),
                const SizedBox(height: VetcatEspaciado.m),
              ] else if (widget.original?.tipo == TipoDeCita.domicilio) ...[
                const Text(
                  'El plan de la clínica no incluye visitas a domicilio: '
                  'esta cita se reprogramará en consultorio.',
                ),
                const SizedBox(height: VetcatEspaciado.m),
              ],
              TextField(
                controller: _dia,
                onChanged: _cambiarDia,
                decoration: InputDecoration(
                  labelText: 'Día',
                  hintText: 'AAAA-MM-DD',
                  errorText: _errorDeDia,
                ),
              ),
              const SizedBox(height: VetcatEspaciado.m),
              Text('Duración', style: titulo),
              Wrap(
                spacing: VetcatEspaciado.s,
                children: [
                  // La duración de la cita original se conserva aunque no
                  // sea de las habituales.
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
              _selector<Consultorio>(
                etiqueta: esDomicilio
                    ? 'Consultorio base para la agenda'
                    : 'Consultorio',
                datos: ref.watch(consultoriosProvider),
                visible: (c) => c.activo,
                valor: _consultorioId,
                id: (c) => c.id,
                nombre: (c) => c.nombre,
                alElegir: (id) {
                  setState(() => _consultorioId = id);
                  _cargarFranjas();
                },
              ),
              const SizedBox(height: VetcatEspaciado.m),
              _selector<Veterinario>(
                etiqueta: 'Veterinario',
                datos: ref.watch(veterinariosProvider),
                visible: permiso.veterinario,
                valor: _veterinarioId,
                id: (v) => v.id,
                nombre: (v) => v.nombre ?? 'Veterinario ${v.id}',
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
              _seccionFranjas(titulo),
              const SizedBox(height: VetcatEspaciado.m),
              TextField(
                controller: _motivo,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Motivo (opcional)',
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: VetcatColores.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        SizedBox(
          width: 160,
          child: FilledButton(
            onPressed: listo ? _guardar : null,
            child: Text(
              _guardando
                  ? 'Guardando…'
                  : _reprograma
                  ? 'Reprogramar'
                  : 'Crear cita',
            ),
          ),
        ),
      ],
    );
  }

  Widget _seccionMascota() {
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
    final elegida = _mascota;
    if (elegida != null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(elegida.mascota.nombre),
        subtitle: Text(
          '${elegida.mascota.especie.etiqueta} · ${elegida.propietario}',
        ),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
            child: Text('Sin mascotas activas con ese texto.'),
          ),
        for (final r in resultados ?? const <MascotaParaCita>[])
          ListTile(
            title: Text(r.mascota.nombre),
            subtitle: Text('${r.mascota.especie.etiqueta} · ${r.propietario}'),
            onTap: () => setState(() => _mascota = r),
          ),
      ],
    );
  }

  Widget _selector<T>({
    required String etiqueta,
    required AsyncValue<List<T>> datos,
    required bool Function(T) visible,
    required int? valor,
    required int Function(T) id,
    required String Function(T) nombre,
    required void Function(int?) alElegir,
  }) => datos.when(
    loading: () => const LinearProgressIndicator(),
    error: (e, _) => Text('$etiqueta: ${mensajeDeError(e)}'),
    data: (todos) {
      final lista = todos.where(visible).toList();
      final existe = lista.any((e) => id(e) == valor);
      // Lo que traía la cita o el filtro ya no se ofrece (baja, otra agenda):
      // se pide elegir otro. Si solo hay una opción, se elige sola.
      final corregido = existe
          ? valor
          : lista.length == 1
          ? id(lista.single)
          : null;
      if (corregido != valor) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) alElegir(corregido);
        });
      }
      return DropdownButtonFormField<int>(
        key: ValueKey('$etiqueta-$corregido'),
        initialValue: corregido,
        isExpanded: true,
        decoration: InputDecoration(labelText: etiqueta),
        items: [
          for (final e in lista)
            DropdownMenuItem(
              value: id(e),
              child: Text(nombre(e), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: alElegir,
      );
    },
  );

  Widget _seccionFranjas(TextStyle? estilo) {
    final franjas = _franjas;
    final titulo = Text('Horarios libres', style: estilo);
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
          const Text(
            'Elige día, consultorio y veterinario para ver los horarios.',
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
            runSpacing: VetcatEspaciado.xs,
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
