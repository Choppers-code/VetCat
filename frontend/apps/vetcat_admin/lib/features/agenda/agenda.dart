import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_configuracion.dart';
import '../../datos/proveedores.dart';
import '../../datos/repositorio_de_agenda.dart';
import 'dialogo_de_cancelar.dart';
import 'dialogo_de_cita.dart';
import 'dialogo_de_disponibilidad.dart';
import 'estilo_de_cita.dart';

enum VistaDeAgenda { dia, semana }

/// Qué parte de la agenda se ve: el día de referencia, la vista y los
/// filtros. [dia] es medianoche en hora de pared (UTC, como `HoraDeClinica`).
class FiltroDeAgenda {
  const FiltroDeAgenda({
    required this.vista,
    required this.dia,
    this.veterinarioId,
    this.consultorioId,
  });

  final VistaDeAgenda vista;
  final DateTime dia;
  final int? veterinarioId;
  final int? consultorioId;

  /// Lunes de la semana de [dia].
  DateTime get lunes => dia.subtract(Duration(days: dia.weekday - 1));

  RangoDeAgenda get rango => switch (vista) {
    VistaDeAgenda.dia => (desde: dia, hasta: dia.add(const Duration(days: 1))),
    VistaDeAgenda.semana => (
      desde: lunes,
      hasta: lunes.add(const Duration(days: 7)),
    ),
  };

  FiltroDeAgenda copia({
    VistaDeAgenda? vista,
    DateTime? dia,
    int? Function()? veterinarioId,
    int? Function()? consultorioId,
  }) => FiltroDeAgenda(
    vista: vista ?? this.vista,
    dia: dia ?? this.dia,
    veterinarioId: veterinarioId == null ? this.veterinarioId : veterinarioId(),
    consultorioId: consultorioId == null ? this.consultorioId : consultorioId(),
  );
}

/// El reloj del navegador; las pruebas lo fijan.
final relojDeAgendaProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

DateTime _medianoche(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _hoy(Ref ref) =>
    _medianoche(horaDePared(ref.read(relojDeAgendaProvider)()));

/// Vista y filtros de la agenda. Otra clínica empieza de nuevo en hoy y sin
/// filtros: los ids de una no valen en la otra (IDA-003).
/// El `id` de veterinario de quien solo agenda en su propia agenda (sin
/// administración ni recepción), según el `sub` del token; `null` para los
/// demás o si no aparece en la lista de la clínica.
final veterinarioPropioProvider = FutureProvider.autoDispose<int?>((ref) async {
  final permiso = ref.watch(permisoDeAgendarProvider);
  final sujeto = permiso.sujeto;
  if (!permiso.soloLaSuya || sujeto == null) return null;
  final veterinarios = await ref.watch(veterinariosProvider.future);
  return veterinarios.where((v) => v.keycloakId == sujeto).firstOrNull?.id;
});

class ControladorDeAgenda extends Notifier<FiltroDeAgenda> {
  /// El filtro propio se pone una sola vez por clínica: si la persona lo
  /// quita, no vuelve.
  bool _propioPuesto = false;

  @override
  FiltroDeAgenda build() {
    ref.watch(clinicaActivaProvider);
    _propioPuesto = false;
    // El veterinario abre su propia agenda (AGE-012); puede quitar el
    // filtro para ver la de toda la clínica.
    ref.listen(veterinarioPropioProvider, (_, siguiente) {
      if (siguiente.value case final id? when !_propioPuesto) {
        _propioPuesto = true;
        state = state.copia(veterinarioId: () => id);
      }
    });
    final propio = ref.read(veterinarioPropioProvider).value;
    _propioPuesto = propio != null;
    return FiltroDeAgenda(
      vista: VistaDeAgenda.dia,
      dia: _hoy(ref),
      veterinarioId: propio,
    );
  }

  void verVista(VistaDeAgenda vista) => state = state.copia(vista: vista);

  void irAHoy() => state = state.copia(dia: _hoy(ref));

  void irA(DateTime dia) => state = state.copia(dia: dia);

  /// Un día o una semana hacia [sentido] (-1 o 1), según la vista.
  void mover(int sentido) => state = state.copia(
    dia: state.dia.add(
      Duration(days: sentido * (state.vista == VistaDeAgenda.dia ? 1 : 7)),
    ),
  );

  void filtrarVeterinario(int? id) =>
      state = state.copia(veterinarioId: () => id);

  void filtrarConsultorio(int? id) =>
      state = state.copia(consultorioId: () => id);
}

final filtroDeAgendaProvider =
    NotifierProvider<ControladorDeAgenda, FiltroDeAgenda>(
      ControladorDeAgenda.new,
    );

/// Citas del rango visible, ordenadas por hora de inicio.
final citasDeAgendaProvider = FutureProvider.autoDispose<List<CitaResponse>>((
  ref,
) async {
  ref.watch(clinicaActivaProvider);
  final filtro = ref.watch(filtroDeAgendaProvider);
  final citas = await ref
      .watch(repositorioDeAgendaProvider)
      .consultar(
        filtro.rango,
        veterinarioId: filtro.veterinarioId,
        consultorioId: filtro.consultorioId,
      );
  return [...citas]..sort((a, b) => a.inicio.compareTo(b.inicio));
});

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

String _fecha(DateTime d) => '${d.day} ${_meses[d.month - 1]} ${d.year}';

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// Título del rango: «martes 8 dic 2026» o «7 – 13 dic 2026».
String tituloDeRango(FiltroDeAgenda filtro) {
  if (filtro.vista == VistaDeAgenda.dia) {
    return '${_dias[filtro.dia.weekday - 1]} ${_fecha(filtro.dia)}';
  }
  final lunes = filtro.lunes;
  final domingo = lunes.add(const Duration(days: 6));
  final inicio = lunes.month == domingo.month
      ? '${lunes.day}'
      : lunes.year == domingo.year
      ? '${lunes.day} ${_meses[lunes.month - 1]}'
      : _fecha(lunes);
  return '$inicio – ${_fecha(domingo)}';
}

/// Agenda de la clínica en vista de día o semana (AGE-012), solo lectura.
/// La ven el administrador, recepción y los veterinarios, igual que
/// `GET /citas`; el backend vuelve a decidir con el token.
class PantallaDeAgenda extends ConsumerWidget {
  const PantallaDeAgenda({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroDeAgendaProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Agenda',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              SizedBox(
                width: 190,
                child: OutlinedButton.icon(
                  onPressed: () => abrirDisponibilidad(context, ref),
                  icon: const Icon(Icons.event_available_outlined),
                  label: const Text('Disponibilidad'),
                ),
              ),
              const SizedBox(width: VetcatEspaciado.s),
              SizedBox(
                width: 180,
                child: FilledButton.icon(
                  onPressed: () => abrirDialogoDeCita(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva cita'),
                ),
              ),
            ],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          const _Controles(),
          const SizedBox(height: VetcatEspaciado.m),
          Text(
            tituloDeRango(filtro),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: VetcatEspaciado.s),
          Expanded(
            child: ref
                .watch(citasDeAgendaProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => VetcatMensaje(
                    mensajeDeError(error),
                    alReintentar: () => ref.invalidate(citasDeAgendaProvider),
                  ),
                  data: (citas) => filtro.vista == VistaDeAgenda.dia
                      ? _VistaDeDia(citas, filtro: filtro)
                      : _VistaDeSemana(citas, filtro: filtro),
                ),
          ),
        ],
      ),
    );
  }
}

class _Controles extends ConsumerWidget {
  const _Controles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroDeAgendaProvider);
    final control = ref.read(filtroDeAgendaProvider.notifier);
    final veterinarios =
        ref.watch(veterinariosProvider).value ?? const <Veterinario>[];
    final consultorios =
        ref.watch(consultoriosProvider).value ?? const <Consultorio>[];
    final etiquetaPaso = filtro.vista == VistaDeAgenda.dia ? 'día' : 'semana';
    return Wrap(
      spacing: VetcatEspaciado.m,
      runSpacing: VetcatEspaciado.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 220,
          child: SegmentedButton<VistaDeAgenda>(
            segments: const [
              ButtonSegment(value: VistaDeAgenda.dia, label: Text('Día')),
              ButtonSegment(value: VistaDeAgenda.semana, label: Text('Semana')),
            ],
            selected: {filtro.vista},
            onSelectionChanged: (s) => control.verVista(s.first),
          ),
        ),
        IconButton(
          tooltip: 'Anterior $etiquetaPaso',
          onPressed: () => control.mover(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        SizedBox(
          width: 90,
          child: OutlinedButton(
            onPressed: control.irAHoy,
            child: const Text('Hoy'),
          ),
        ),
        IconButton(
          tooltip: 'Siguiente $etiquetaPaso',
          onPressed: () => control.mover(1),
          icon: const Icon(Icons.chevron_right),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<int?>(
            key: ValueKey('veterinario-${filtro.veterinarioId}'),
            // Un id que ya no está en la lista (otro filtro, baja) no rompe
            // el desplegable: se muestra «Todos».
            initialValue: veterinarios.any((v) => v.id == filtro.veterinarioId)
                ? filtro.veterinarioId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Veterinario'),
            items: [
              const DropdownMenuItem(child: Text('Todos')),
              for (final v in veterinarios)
                DropdownMenuItem(
                  value: v.id,
                  child: Text(
                    v.nombre ?? 'Veterinario ${v.id}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: control.filtrarVeterinario,
          ),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<int?>(
            key: ValueKey('consultorio-${filtro.consultorioId}'),
            initialValue: consultorios.any((c) => c.id == filtro.consultorioId)
                ? filtro.consultorioId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Consultorio'),
            items: [
              const DropdownMenuItem(child: Text('Todos')),
              for (final c in consultorios)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    c.activo ? c.nombre : '${c.nombre} (inactivo)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: control.filtrarConsultorio,
          ),
        ),
      ],
    );
  }
}

String _cuantas(int n) => n == 1 ? '1 cita' : '$n citas';

bool _hayFiltros(FiltroDeAgenda f) =>
    f.veterinarioId != null || f.consultorioId != null;

class _VistaDeDia extends StatelessWidget {
  const _VistaDeDia(this.citas, {required this.filtro});

  final List<CitaResponse> citas;
  final FiltroDeAgenda filtro;

  @override
  Widget build(BuildContext context) {
    if (citas.isEmpty) {
      return VetcatMensaje(
        _hayFiltros(filtro)
            ? 'No hay citas este día con estos filtros.'
            : 'No hay citas este día.',
      );
    }
    return ListView(
      children: [
        Text(
          _cuantas(citas.length),
          style: const TextStyle(color: VetcatColores.textoSecundario),
        ),
        const SizedBox(height: VetcatEspaciado.s),
        for (final cita in citas) TarjetaDeCita(cita),
      ],
    );
  }
}

class _VistaDeSemana extends ConsumerWidget {
  const _VistaDeSemana(this.citas, {required this.filtro});

  final List<CitaResponse> citas;
  final FiltroDeAgenda filtro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (citas.isEmpty) {
      return VetcatMensaje(
        _hayFiltros(filtro)
            ? 'No hay citas esta semana con estos filtros.'
            : 'No hay citas esta semana.',
      );
    }
    final hoy = _medianoche(horaDePared(ref.read(relojDeAgendaProvider)()));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _ColumnaDelDia(
              dia: filtro.lunes.add(Duration(days: i)),
              esHoy: filtro.lunes.add(Duration(days: i)) == hoy,
              citas: [
                for (final c in citas)
                  if (_medianoche(c.inicio) ==
                      filtro.lunes.add(Duration(days: i)))
                    c,
              ],
            ),
          ),
      ],
    );
  }
}

class _ColumnaDelDia extends StatelessWidget {
  const _ColumnaDelDia({
    required this.dia,
    required this.esHoy,
    required this.citas,
  });

  final DateTime dia;
  final bool esHoy;
  final List<CitaResponse> citas;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: VetcatEspaciado.xs),
    decoration: BoxDecoration(
      color: esHoy ? VetcatColores.suave : null,
      borderRadius: BorderRadius.circular(VetcatRadios.s),
      border: Border.all(color: VetcatColores.borde),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.s),
          child: Text(
            '${_dias[dia.weekday - 1].substring(0, 3)} ${dia.day}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: VetcatTipografia.pesoEnfasis),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: citas.isEmpty
              ? const Center(
                  child: Text(
                    'Sin citas',
                    style: TextStyle(color: VetcatColores.textoSecundario),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(VetcatEspaciado.xs),
                  children: [
                    for (final cita in citas)
                      TarjetaDeCita(cita, compacta: true),
                  ],
                ),
        ),
      ],
    ),
  );
}

/// Una cita en la agenda: hora, mascota, propietario, veterinario, lugar y
/// estado en texto (el color nunca es lo único que lo distingue).
/// Abre el diálogo de nueva cita, o de reprogramar [original], y al
/// guardar vuelve a pedir la agenda.
Future<void> abrirDialogoDeCita(
  BuildContext context,
  WidgetRef ref, {
  CitaResponse? original,
  FranjaParaAgendar? en,
}) async {
  final mensajes = ScaffoldMessenger.of(context);
  final guardada = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DialogoDeCita(
      diaInicial: en?.dia ?? ref.read(filtroDeAgendaProvider).dia,
      original: original,
      duracionInicial: en?.duracion,
      consultorioInicial: en?.consultorioId,
      veterinarioInicial: en?.veterinarioId,
      franjaInicial: en?.franja.inicioTexto,
    ),
  );
  if (guardada != true) return;
  // Agendada desde la disponibilidad: la agenda va al día de la cita.
  if (en != null) ref.read(filtroDeAgendaProvider.notifier).irA(en.dia);
  ref.invalidate(citasDeAgendaProvider);
  mensajes.showSnackBar(
    SnackBar(
      content: Text(
        original == null
            ? 'Cita creada.'
            : 'Cita reprogramada: la nueva queda pendiente.',
      ),
    ),
  );
}

/// Consulta de disponibilidad; si se elige una franja, abre la nueva cita
/// en ella.
Future<void> abrirDisponibilidad(BuildContext context, WidgetRef ref) async {
  final elegida = await showDialog<FranjaParaAgendar>(
    context: context,
    builder: (_) => DialogoDeDisponibilidad(
      diaInicial: ref.read(filtroDeAgendaProvider).dia,
    ),
  );
  if (elegida == null || !context.mounted) return;
  await abrirDialogoDeCita(context, ref, en: elegida);
}

/// Confirma y cancela [cita]. Con o sin éxito se vuelve a leer la agenda:
/// un 409 significa que la cita ya cambió.
Future<void> abrirDialogoDeCancelar(
  BuildContext context,
  WidgetRef ref,
  CitaResponse cita,
) async {
  final mensajes = ScaffoldMessenger.of(context);
  final cancelada = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DialogoDeCancelar(cita),
  );
  if (cancelada == null) return;
  ref.invalidate(citasDeAgendaProvider);
  if (cancelada) {
    mensajes.showSnackBar(const SnackBar(content: Text('Cita cancelada.')));
  }
}

class TarjetaDeCita extends ConsumerWidget {
  const TarjetaDeCita(this.cita, {this.compacta = false, super.key});

  final CitaResponse cita;
  final bool compacta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permiso = ref.watch(permisoDeAgendarProvider);
    final reprogramable = permiso.reprogramar(cita);
    final cancelable = permiso.cancelar(cita);
    final cancelada = cita.estado == EstadoDeCita.cancelada;
    final secundario = const TextStyle(
      color: VetcatColores.textoSecundario,
      fontSize: VetcatTipografia.cuerpoPequeno,
    );
    final lineas = <Widget>[
      Text(
        '${_hora(cita.inicio)} – ${_hora(cita.fin)}',
        style: const TextStyle(fontWeight: VetcatTipografia.pesoEnfasis),
      ),
      Text(
        cita.propietarioNombre == null || compacta
            ? cita.mascotaEtiqueta
            : '${cita.mascotaEtiqueta} · ${cita.propietarioNombre}',
        style: TextStyle(
          decoration: cancelada ? TextDecoration.lineThrough : null,
        ),
      ),
      Text(
        compacta
            ? cita.veterinarioEtiqueta
            : '${cita.veterinarioEtiqueta} · ${cita.lugarEtiqueta}',
        style: secundario,
      ),
      if (!compacta && cita.motivo != null && cita.motivo!.isNotEmpty)
        Text(cita.motivo!, style: secundario),
      const SizedBox(height: VetcatEspaciado.xs),
      Row(
        children: [
          Expanded(
            child: Text(
              textoDeEstado(cita.estado),
              style: TextStyle(
                color: colorDeEstado(cita.estado),
                fontSize: VetcatTipografia.etiqueta,
                fontWeight: VetcatTipografia.pesoEnfasis,
              ),
            ),
          ),
          if (reprogramable)
            IconButton(
              tooltip: 'Reprogramar',
              visualDensity: VisualDensity.compact,
              onPressed: () => abrirDialogoDeCita(context, ref, original: cita),
              icon: const Icon(Icons.edit_calendar_outlined),
            ),
          if (cancelable)
            IconButton(
              tooltip: 'Cancelar cita',
              visualDensity: VisualDensity.compact,
              onPressed: () => abrirDialogoDeCancelar(context, ref, cita),
              icon: const Icon(Icons.event_busy_outlined),
            ),
        ],
      ),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: VetcatEspaciado.s),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: colorDeVeterinario(cita.veterinarioId),
              width: 4,
            ),
          ),
        ),
        padding: const EdgeInsets.all(VetcatEspaciado.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: lineas,
        ),
      ),
    );
  }
}
