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
            ahora: horaDePared(ref.watch(ahoraProvider)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rango = _rango;
    final hoy = _fecha(ref.watch(ahoraProvider));
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                VetcatEspaciado.m,
                VetcatEspaciado.s,
                VetcatEspaciado.m,
                0,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<VistaDeAgenda>(
                          segments: const [
                            ButtonSegment(
                              value: VistaDeAgenda.dia,
                              label: Text('Día'),
                            ),
                            ButtonSegment(
                              value: VistaDeAgenda.semana,
                              label: Text('Semana'),
                            ),
                          ],
                          selected: {_vista},
                          onSelectionChanged: (s) =>
                              setState(() => _vista = s.first),
                        ),
                      ),
                      const SizedBox(width: VetcatEspaciado.s),
                      TextButton.icon(
                        onPressed: () => setState(() => _dia = hoy),
                        icon: const Icon(Icons.today),
                        label: const Text('Hoy'),
                      ),
                    ],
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
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: VetcatTipografia.pesoEnfasis,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Siguiente',
                        onPressed: () => _mover(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  if (_vista == VistaDeAgenda.dia)
                    _TiraDeLaSemana(
                      dia: _dia,
                      hoy: hoy,
                      alElegir: (d) => setState(() => _dia = d),
                    ),
                  const SizedBox(height: VetcatEspaciado.s),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(Rutas.solicitudes),
                          icon: const Icon(Icons.inbox_outlined),
                          label: const Text('Solicitudes'),
                        ),
                      ),
                      const SizedBox(width: VetcatEspaciado.s),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(Rutas.cancelaciones),
                          icon: const Icon(Icons.event_busy_outlined),
                          label: const Text('Cancelaciones'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: VetcatEspaciado.s),
                ],
              ),
            ),
            Expanded(
              child: ref
                  .watch(agendaProvider(rango))
                  .when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => VetcatMensaje(
                      _texto(e),
                      alReintentar: () => ref.invalidate(agendaProvider(rango)),
                    ),
                    data: (citas) => _conLeyenda(rango, citas),
                  ),
            ),
          ],
        ),
        Positioned(
          right: VetcatEspaciado.m,
          bottom: VetcatEspaciado.m,
          child: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => context.push(Rutas.nuevaCita),
            icon: const Icon(Icons.add),
            label: const Text('Nueva cita'),
          ),
        ),
      ],
    );
  }
}

const _iniciales = ['lu', 'ma', 'mi', 'ju', 'vi', 'sá', 'do'];

/// Los siete días de la semana del día elegido. Tocar uno lo abre; hoy lleva
/// un borde coral aunque no esté elegido.
class _TiraDeLaSemana extends StatelessWidget {
  const _TiraDeLaSemana({
    required this.dia,
    required this.hoy,
    required this.alElegir,
  });

  final DateTime dia;
  final DateTime hoy;
  final ValueChanged<DateTime> alElegir;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final lunes = _lunesDe(dia);
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final d = lunes.add(Duration(days: i));
                final elegido = d == dia;
                final color = elegido
                    ? VetcatColores.sobrePrincipal
                    : VetcatColores.texto;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Semantics(
                    button: true,
                    selected: elegido,
                    label: _titulo(d),
                    excludeSemantics: true,
                    child: Material(
                      color: elegido
                          ? VetcatColores.principal
                          : VetcatColores.superficie,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(VetcatRadios.m),
                        side: d == hoy && !elegido
                            ? const BorderSide(
                                color: VetcatColores.acento,
                                width: 2,
                              )
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(VetcatRadios.m),
                        onTap: () => alElegir(d),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: VetcatEspaciado.s,
                          ),
                          child: Column(
                            children: [
                              Text(
                                _iniciales[i],
                                style: textos.labelSmall?.copyWith(
                                  color: color,
                                ),
                              ),
                              Text(
                                '${d.day}',
                                style: textos.titleMedium?.copyWith(
                                  color: color,
                                  fontWeight: VetcatTipografia.pesoEnfasis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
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
    required this.ahora,
  });

  final DateTime inicio;
  final int dias;
  final List<CitaResponse> citas;
  final bool conTitulos;

  /// En hora de pared con etiqueta UTC ([horaDePared]), como las de las citas.
  final DateTime ahora;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    final ordenadas = [...citas]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return ListView(
      // Abajo deja sitio al botón «Nueva cita».
      padding: const EdgeInsets.fromLTRB(
        VetcatEspaciado.m,
        0,
        VetcatEspaciado.m,
        VetcatEspaciado.xl * 3,
      ),
      children: [
        for (var i = 0; i < dias; i++) ...[
          if (conTitulos)
            Padding(
              padding: const EdgeInsets.only(top: VetcatEspaciado.m),
              child: Text(
                _titulo(inicio.add(Duration(days: i))),
                style: tema.titleSmall?.copyWith(
                  fontWeight: VetcatTipografia.pesoEnfasis,
                ),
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
    return _lineaDeTiempo(
      delDia,
      // Los huecos libres solo en la vista de día, que es donde se agenda.
      conHuecos: !conTitulos,
      ahora: _fecha(ahora) == dia ? ahora : null,
    );
  }
}

/// Hueco mínimo entre citas que vale la pena mostrar como libre.
const _huecoMinimo = Duration(minutes: 30);

/// Las citas del día en orden, con los huecos libres entre ellas y la marca
/// de «ahora» si el día es hoy. Una cita cancelada no ocupa la agenda: no
/// parte un hueco.
List<Widget> _lineaDeTiempo(
  List<CitaResponse> citas, {
  required bool conHuecos,
  required DateTime? ahora,
}) {
  final filas = <(DateTime, Widget)>[];
  DateTime? finOcupado;
  for (final c in citas) {
    final ocupa = c.estado != EstadoDeCita.cancelada;
    if (conHuecos &&
        ocupa &&
        finOcupado != null &&
        c.inicio.difference(finOcupado) >= _huecoMinimo) {
      filas.add((finOcupado, _Hueco(desde: finOcupado, hasta: c.inicio)));
    }
    filas.add((
      c.inicio,
      _Paso(
        hora: _hora(c.inicio),
        punto: colorDeEstado(c.estado),
        hijo: _TarjetaDeCita(cita: c),
      ),
    ));
    if (ocupa && (finOcupado == null || c.fin.isAfter(finOcupado))) {
      finOcupado = c.fin;
    }
  }
  if (ahora != null) {
    final i = filas.indexWhere((f) => f.$1.isAfter(ahora));
    filas.insert(i < 0 ? filas.length : i, (ahora, _Ahora(ahora)));
  }
  return [for (final f in filas) f.$2];
}

/// Una fila de la línea de tiempo: la hora, el punto sobre la línea y lo que
/// va a la derecha.
class _Paso extends StatelessWidget {
  const _Paso({
    required this.hora,
    required this.punto,
    required this.hijo,
    this.estiloDeHora,
  });

  final String hora;
  final Color punto;
  final Widget hijo;
  final TextStyle? estiloDeHora;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    // La línea va detrás y ocupa el alto de la fila, sea cual sea: sin
    // IntrinsicHeight, que recorta las tarjetas de tres líneas.
    return Stack(
      children: [
        const Positioned(
          left: _anchoDeHora + _anchoDeLinea / 2 - 1,
          top: 0,
          bottom: 0,
          child: SizedBox(
            width: 2,
            child: ColoredBox(color: VetcatColores.borde),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _anchoDeHora,
              child: Padding(
                padding: const EdgeInsets.only(top: VetcatEspaciado.m),
                child: Text(
                  hora,
                  style:
                      estiloDeHora ??
                      textos.labelLarge?.copyWith(
                        color: VetcatColores.textoSecundario,
                      ),
                ),
              ),
            ),
            SizedBox(
              width: _anchoDeLinea,
              child: Padding(
                padding: const EdgeInsets.only(top: VetcatEspaciado.m + 3),
                child: Center(
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: punto,
                      shape: BoxShape.circle,
                      border: Border.all(color: VetcatColores.fondo, width: 2),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: VetcatEspaciado.s),
            Expanded(child: hijo),
          ],
        ),
      ],
    );
  }
}

const double _anchoDeHora = 48;
const double _anchoDeLinea = 20;

/// Tiempo libre entre dos citas. Tocarlo abre el formulario de cita.
class _Hueco extends StatelessWidget {
  const _Hueco({required this.desde, required this.hasta});

  final DateTime desde;
  final DateTime hasta;

  @override
  Widget build(BuildContext context) => _Paso(
    hora: _hora(desde),
    punto: VetcatColores.suave,
    hijo: Padding(
      padding: const EdgeInsets.only(top: VetcatEspaciado.s),
      child: Material(
        color: VetcatColores.suave,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VetcatRadios.l),
          side: const BorderSide(color: VetcatColores.borde),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(VetcatRadios.l),
          onTap: () => context.push(Rutas.nuevaCita),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: VetcatEspaciado.m,
              vertical: VetcatEspaciado.s + 2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Libre · ${_hora(desde)} – ${_hora(hasta)}',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: VetcatColores.principalOscuro),
                  ),
                ),
                const Icon(Icons.add, color: VetcatColores.principalOscuro),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// La hora actual sobre la línea de tiempo de hoy.
class _Ahora extends StatelessWidget {
  const _Ahora(this.ahora);

  final DateTime ahora;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Ahora, ${_hora(ahora)}',
    excludeSemantics: true,
    child: _Paso(
      hora: _hora(ahora),
      punto: VetcatColores.acento,
      estiloDeHora: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: VetcatColores.texto,
        fontWeight: VetcatTipografia.pesoEnfasis,
      ),
      hijo: Padding(
        padding: const EdgeInsets.only(top: VetcatEspaciado.m + 8),
        child: Align(
          alignment: Alignment.topLeft,
          child: Container(
            height: 2,
            width: double.infinity,
            color: VetcatColores.acento,
          ),
        ),
      ),
    ),
  );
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
