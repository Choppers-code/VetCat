import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../navegacion/destinos.dart';
import 'estilo_de_cita.dart';
import 'ficha_de_cita.dart';
import 'leyenda_de_agenda.dart';
import 'repositorio_de_agenda.dart';

enum VistaDeAgenda { dia, semana }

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

/// Solo la fecha, en el mismo formato de hora de pared que las citas.
DateTime _fecha(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _lunesDe(DateTime d) =>
    _fecha(d).subtract(Duration(days: d.weekday - 1));

String _dosCifras(int n) => n.toString().padLeft(2, '0');

String _hora(DateTime d) => '${_dosCifras(d.hour)}:${_dosCifras(d.minute)}';

String _diaCorto(DateTime d) => '${d.day} ${_meses[d.month - 1]}';

String _titulo(DateTime d) =>
    '${_dias[d.weekday - 1]} ${_diaCorto(d)} ${d.year}';

String _texto(Object error) => switch (error) {
  ErrorDeApi(tipo: TipoDeError.entradaInvalida, :final mensaje) => mensaje,
  ErrorDeApi(:final tipo) => ErrorDeApi.mensajePorTipo(tipo),
  _ => ErrorDeApi.mensajePorTipo(TipoDeError.desconocido),
};

/// Agenda de la clínica por día o por semana (AGE-012). Solo lee: crear y
/// cambiar citas son otras pantallas. Sin lógica de negocio: lo que se ve es lo
/// que devuelve la API, en la hora de la clínica.
class PantallaDeAgenda extends ConsumerStatefulWidget {
  const PantallaDeAgenda({super.key});

  @override
  ConsumerState<PantallaDeAgenda> createState() => _PantallaDeAgendaState();
}

class _PantallaDeAgendaState extends ConsumerState<PantallaDeAgenda> {
  VistaDeAgenda _vista = VistaDeAgenda.dia;
  late DateTime _dia = _fecha(ref.read(ahoraProvider));

  /// Veterinario elegido en la leyenda; `null` muestra todos.
  int? _veterinario;

  DateTime get _inicio => _vista == VistaDeAgenda.dia ? _dia : _lunesDe(_dia);

  int get _diasDelRango => _vista == VistaDeAgenda.dia ? 1 : 7;

  RangoDeAgenda get _rango =>
      (desde: _inicio, hasta: _inicio.add(Duration(days: _diasDelRango)));

  void _mover(int pasos) =>
      setState(() => _dia = _dia.add(Duration(days: pasos * _diasDelRango)));

  String get _etiqueta {
    if (_vista == VistaDeAgenda.dia) return _titulo(_dia);
    final fin = _inicio.add(const Duration(days: 6));
    return '${_diaCorto(_inicio)} – ${_diaCorto(fin)} ${fin.year}';
  }

  /// La leyenda sale de las citas cargadas y filtra sin volver a pedirlas. Si
  /// el veterinario elegido no tiene citas en este rango, se muestran todas.
  Widget _conLeyenda(RangoDeAgenda rango, List<CitaResponse> citas) {
    final porId = {for (final c in citas) c.veterinarioId: c.veterinarioNombre};
    final ids = porId.keys.toList()..sort();
    final veterinarios = {for (final id in ids) id: porId[id]};
    final elegido = veterinarios.containsKey(_veterinario)
        ? _veterinario
        : null;
    return Column(
      children: [
        LeyendaDeAgenda(
          veterinarios: veterinarios,
          elegido: elegido,
          alElegir: (id) => setState(() => _veterinario = id),
        ),
        Expanded(
          child: _Citas(
            inicio: rango.desde,
            dias: _diasDelRango,
            citas: [
              for (final c in citas)
                if (elegido == null || c.veterinarioId == elegido) c,
            ],
            conTitulos: _vista == VistaDeAgenda.semana,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rango = _rango;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(VetcatEspaciado.m),
          child: Column(
            children: [
              SegmentedButton<VistaDeAgenda>(
                segments: const [
                  ButtonSegment(value: VistaDeAgenda.dia, label: Text('Día')),
                  ButtonSegment(
                    value: VistaDeAgenda.semana,
                    label: Text('Semana'),
                  ),
                ],
                selected: {_vista},
                onSelectionChanged: (s) => setState(() => _vista = s.first),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Anterior',
                    onPressed: () => _mover(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      _etiqueta,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Siguiente',
                    onPressed: () => _mover(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _dia = _fecha(ref.read(ahoraProvider))),
                child: const Text('Hoy'),
              ),
              Wrap(
                spacing: VetcatEspaciado.s,
                runSpacing: VetcatEspaciado.s,
                children: [
                  FilledButton.icon(
                    onPressed: () => context.push(Rutas.nuevaCita),
                    icon: const Icon(Icons.add),
                    label: const Text('Nueva cita'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(Rutas.solicitudes),
                    icon: const Icon(Icons.inbox_outlined),
                    label: const Text('Solicitudes'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(Rutas.cancelaciones),
                    icon: const Icon(Icons.event_busy_outlined),
                    label: const Text('Cancelaciones'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ref
              .watch(agendaProvider(rango))
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => VetcatMensaje(
                  _texto(e),
                  alReintentar: () => ref.invalidate(agendaProvider(rango)),
                ),
                data: (citas) => _conLeyenda(rango, citas),
              ),
        ),
      ],
    );
  }
}

class _Citas extends StatelessWidget {
  const _Citas({
    required this.inicio,
    required this.dias,
    required this.citas,
    required this.conTitulos,
  });

  final DateTime inicio;
  final int dias;
  final List<CitaResponse> citas;
  final bool conTitulos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    final ordenadas = [...citas]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: VetcatEspaciado.m),
      children: [
        for (var i = 0; i < dias; i++) ...[
          if (conTitulos)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.m),
              child: Text(
                _titulo(inicio.add(Duration(days: i))),
                style: tema.titleSmall,
              ),
            ),
          ..._delDia(ordenadas, inicio.add(Duration(days: i))),
        ],
      ],
    );
  }

  List<Widget> _delDia(List<CitaResponse> ordenadas, DateTime dia) {
    final delDia = ordenadas.where((c) => _fecha(c.inicio) == dia).toList();
    if (delDia.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: VetcatEspaciado.s),
          child: Text('Sin citas'),
        ),
      ];
    }
    return [for (final c in delDia) _TarjetaDeCita(cita: c)];
  }
}

class _TarjetaDeCita extends StatelessWidget {
  const _TarjetaDeCita({required this.cita});

  final CitaResponse cita;

  @override
  Widget build(BuildContext context) {
    final lugar = cita.lugarEtiqueta;
    final cancelada = cita.estado == EstadoDeCita.cancelada;
    // Una cita cancelada sigue a la vista, atenuada y tachada.
    return Opacity(
      opacity: cancelada ? 0.55 : 1,
      child: Card(
        margin: const EdgeInsets.only(top: VetcatEspaciado.s),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: colorDeVeterinario(cita.veterinarioId),
                width: VetcatEspaciado.s,
              ),
            ),
          ),
          child: ListTile(
            onTap: () => abrirFichaDeCita(context, cita),
            title: Text(
              '${_hora(cita.inicio)} – ${_hora(cita.fin)} · $lugar',
              style: cancelada
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null,
            ),
            subtitle: Text(
              [
                [
                  cita.mascotaEtiqueta,
                  if (cita.propietarioNombre != null) cita.propietarioNombre!,
                  cita.veterinarioEtiqueta,
                ].join(' · '),
                if (cita.motivo != null && cita.motivo!.isNotEmpty)
                  cita.motivo!,
              ].join('\n'),
            ),
            isThreeLine: cita.motivo != null && cita.motivo!.isNotEmpty,
            trailing: EtiquetaDeEstado(cita.estado),
          ),
        ),
      ),
    );
  }
}
