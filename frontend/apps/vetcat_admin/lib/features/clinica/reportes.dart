import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import '../../datos/errores.dart';
import '../../datos/modelos_de_reporte.dart';
import '../../datos/proveedores.dart';
import '../../datos/proveedores_de_reportes.dart';

/// Reportes de la clínica activa (REP-001 a REP-004).
///
/// Solo `clinica_admin` y solo si el plan incluye `reportes` (PLA-004). La
/// guarda del router y el backend lo vuelven a decidir.
class PantallaDeReportes extends ConsumerWidget {
  const PantallaDeReportes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(miPlanProvider);
    return Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.l),
      child: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => VetcatMensaje(
          mensajeDeError(error),
          alReintentar: () => ref.invalidate(miPlanProvider),
        ),
        data: (ficha) => ficha.funciones.contains('reportes')
            ? _Reportes(funciones: ficha.funciones)
            : const _SinReportes(),
      ),
    );
  }
}

/// El plan no incluye reportes: se dice como tal, no como error (PLA-004).
class _SinReportes extends StatelessWidget {
  const _SinReportes();

  @override
  Widget build(BuildContext context) => const VetcatMensaje(
    'El plan de esta clínica no incluye reportes. '
    'Pide a la plataforma que active la función en tu plan.',
  );
}

/// Pestañas que el plan permite; cada reporte exige además sus funciones.
class _Reportes extends ConsumerWidget {
  const _Reportes({required this.funciones});

  final List<String> funciones;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pestanas = <({String titulo, Widget vista})>[
      (titulo: 'Citas', vista: const _ReporteDeCitas()),
      if (funciones.contains('ventas'))
        (titulo: 'Ventas', vista: const _ReporteDeVentas()),
      (titulo: 'Vacunas', vista: const _ReporteDeVacunas()),
      if (funciones.contains('ventas') && funciones.contains('inventario'))
        (titulo: 'Productos', vista: const _ReporteDeProductos()),
    ];
    return DefaultTabController(
      length: pestanas.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reportes', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: VetcatEspaciado.m),
          const _SelectorDeRango(),
          const SizedBox(height: VetcatEspaciado.m),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final pestana in pestanas) Tab(text: pestana.titulo)],
          ),
          const SizedBox(height: VetcatEspaciado.m),
          Expanded(
            child: TabBarView(
              children: [for (final pestana in pestanas) pestana.vista],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rango compartido por los cuatro reportes; las fechas van en días de la
/// clínica y el backend las interpreta en su zona.
class _SelectorDeRango extends ConsumerWidget {
  const _SelectorDeRango();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rango = ref.watch(rangoDeReportesProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(VetcatEspaciado.m),
        child: Row(
          children: [
            const Icon(Icons.date_range_outlined),
            const SizedBox(width: VetcatEspaciado.s),
            Expanded(
              child: Text(
                'Del ${fechaCorta(fechaDeContrato(rango.desde))} '
                'al ${fechaCorta(fechaDeContrato(rango.hasta))}',
              ),
            ),
            const SizedBox(width: VetcatEspaciado.s),
            TextButton.icon(
              onPressed: () => _elegir(context, ref, rango),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Cambiar rango'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _elegir(
    BuildContext context,
    WidgetRef ref,
    RangoDeFechas rango,
  ) async {
    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: rango.desde, end: rango.hasta),
      helpText: 'Elige el rango del reporte',
      saveText: 'Aplicar',
      cancelText: 'Cancelar',
      fieldStartLabelText: 'Desde',
      fieldEndLabelText: 'Hasta',
    );
    if (elegido == null) return;
    ref.read(rangoDeReportesProvider.notifier).cambiar((
      desde: elegido.start,
      hasta: elegido.end,
    ));
  }
}

/// Carga, error y datos de un reporte, con el mismo trato en los cuatro.
class _CargaDeReporte<T> extends StatelessWidget {
  const _CargaDeReporte({
    required this.valor,
    required this.alReintentar,
    required this.contenido,
  });

  final AsyncValue<T> valor;
  final VoidCallback alReintentar;
  final Widget Function(T datos) contenido;

  @override
  Widget build(BuildContext context) => valor.when(
    loading: () => const Padding(
      padding: EdgeInsets.all(VetcatEspaciado.l),
      child: Center(child: CircularProgressIndicator()),
    ),
    error: (error, _) =>
        VetcatMensaje(mensajeDeError(error), alReintentar: alReintentar),
    data: contenido,
  );
}

// ---------------------------------------------------------------------------
// Citas (REP-001)
// ---------------------------------------------------------------------------

class _ReporteDeCitas extends ConsumerStatefulWidget {
  const _ReporteDeCitas();

  @override
  ConsumerState<_ReporteDeCitas> createState() => _ReporteDeCitasState();
}

class _ReporteDeCitasState extends ConsumerState<_ReporteDeCitas> {
  /// `0` es «todos»: el contrato omite el parámetro cuando no hay filtro.
  int _veterinarioId = 0;

  @override
  Widget build(BuildContext context) {
    final rango = ref.watch(rangoDeReportesProvider);
    final consulta = (
      desde: fechaDeContrato(rango.desde),
      hasta: fechaDeContrato(rango.hasta),
      veterinarioId: _veterinarioId == 0 ? null : _veterinarioId,
    );
    final veterinarios =
        ref.watch(veterinariosDeLaClinicaProvider).value ?? const [];
    return ListView(
      children: [
        _FiltroDeVeterinario(
          seleccionado: _veterinarioId,
          alCambiar: (id) => setState(() => _veterinarioId = id),
        ),
        const SizedBox(height: VetcatEspaciado.m),
        _CargaDeReporte(
          valor: ref.watch(reporteDeCitasProvider(consulta)),
          alReintentar: () => ref.invalidate(reporteDeCitasProvider(consulta)),
          contenido: (reporte) =>
              _ContenidoDeCitas(reporte: reporte, veterinarios: veterinarios),
        ),
      ],
    );
  }
}

class _FiltroDeVeterinario extends ConsumerWidget {
  const _FiltroDeVeterinario({
    required this.seleccionado,
    required this.alCambiar,
  });

  final int seleccionado;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final veterinarios = ref.watch(veterinariosDeLaClinicaProvider);
    return veterinarios.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => Row(
        children: [
          const Expanded(
            child: Text('No se pudo cargar la lista de veterinarios.'),
          ),
          TextButton(
            onPressed: () => ref.invalidate(veterinariosDeLaClinicaProvider),
            child: const Text('Reintentar'),
          ),
        ],
      ),
      data: (lista) => DropdownButtonFormField<int>(
        initialValue: seleccionado,
        decoration: const InputDecoration(labelText: 'Veterinario'),
        items: [
          const DropdownMenuItem(value: 0, child: Text('Todos')),
          for (final veterinario in lista)
            DropdownMenuItem(
              value: veterinario.id,
              child: Text(
                veterinario.nombre ?? 'Veterinario ${veterinario.id}',
              ),
            ),
        ],
        onChanged: (valor) {
          if (valor != null) alCambiar(valor);
        },
      ),
    );
  }
}

class _ContenidoDeCitas extends StatelessWidget {
  const _ContenidoDeCitas({required this.reporte, required this.veterinarios});

  final ReporteDeCitas reporte;
  final List<VeterinarioResponse> veterinarios;

  @override
  Widget build(BuildContext context) {
    String nombreDeVeterinario(int id) {
      for (final veterinario in veterinarios) {
        if (veterinario.id == id) {
          return veterinario.nombre ?? 'Veterinario $id';
        }
      }
      return 'Veterinario $id';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: VetcatEspaciado.m,
          runSpacing: VetcatEspaciado.m,
          children: [_Total('Total de citas', '${reporte.total}')],
        ),
        const SizedBox(height: VetcatEspaciado.m),
        if (reporte.total == 0)
          const Text('No hay citas en el rango.')
        else ...[
          _Tabla(
            titulo: 'Por estado',
            columnas: const ['Estado', 'Citas', 'Porcentaje'],
            filas: [
              for (final estado in reporte.porEstado)
                [
                  _nombreDeEstado(estado.estado),
                  '${estado.citas}',
                  '${estado.porcentaje} %',
                ],
            ],
            vacio: 'Sin estados en el rango.',
          ),
          _Tabla(
            titulo: 'Por veterinario',
            columnas: const ['Veterinario', 'Citas'],
            filas: [
              for (final conteo in reporte.porVeterinario)
                [nombreDeVeterinario(conteo.veterinarioId), '${conteo.citas}'],
            ],
            vacio: 'No hay citas por veterinario en el rango.',
          ),
        ],
      ],
    );
  }
}

String _nombreDeEstado(String estado) => switch (estado) {
  'PENDIENTE' => 'Pendiente',
  'CONFIRMADA' => 'Confirmada',
  'ATENDIDA' => 'Atendida',
  'NO_ASISTIO' => 'No asistió',
  'CANCELADA' => 'Cancelada',
  _ => estado,
};

// ---------------------------------------------------------------------------
// Ventas (REP-002)
// ---------------------------------------------------------------------------

class _ReporteDeVentas extends ConsumerWidget {
  const _ReporteDeVentas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rango = ref.watch(rangoDeReportesProvider);
    final consulta = (
      desde: fechaDeContrato(rango.desde),
      hasta: fechaDeContrato(rango.hasta),
    );
    return ListView(
      children: [
        _CargaDeReporte(
          valor: ref.watch(reporteDeVentasProvider(consulta)),
          alReintentar: () => ref.invalidate(reporteDeVentasProvider(consulta)),
          contenido: (reporte) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: VetcatEspaciado.m,
                runSpacing: VetcatEspaciado.m,
                children: [
                  _Total('Tickets pagados', '${reporte.tickets}'),
                  _Total('Total vendido', importe(reporte.total)),
                ],
              ),
              const SizedBox(height: VetcatEspaciado.m),
              _Tabla(
                titulo: 'Por día',
                columnas: const ['Día', 'Tickets', 'Total'],
                filas: [
                  for (final dia in reporte.porDia)
                    [fechaCorta(dia.dia), '${dia.tickets}', importe(dia.total)],
                ],
                vacio: 'No hay ventas pagadas en el rango.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Vacunas aplicadas (REP-003)
// ---------------------------------------------------------------------------

class _ReporteDeVacunas extends ConsumerWidget {
  const _ReporteDeVacunas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rango = ref.watch(rangoDeReportesProvider);
    final consulta = (
      desde: fechaDeContrato(rango.desde),
      hasta: fechaDeContrato(rango.hasta),
    );
    return ListView(
      children: [
        _CargaDeReporte(
          valor: ref.watch(reporteDeVacunasProvider(consulta)),
          alReintentar: () =>
              ref.invalidate(reporteDeVacunasProvider(consulta)),
          contenido: (reporte) => _Tabla(
            titulo: 'Dosis aplicadas por vacuna',
            columnas: const ['Vacuna', 'Dosis'],
            filas: [
              for (final vacuna in reporte.porVacuna)
                [vacuna.nombre, '${vacuna.dosis}'],
            ],
            vacio: 'No hay dosis aplicadas en el rango.',
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Productos (REP-004)
// ---------------------------------------------------------------------------

class _ReporteDeProductos extends ConsumerWidget {
  const _ReporteDeProductos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rango = ref.watch(rangoDeReportesProvider);
    final consulta = (
      desde: fechaDeContrato(rango.desde),
      hasta: fechaDeContrato(rango.hasta),
    );
    return ListView(
      children: [
        _CargaDeReporte(
          valor: ref.watch(reporteDeProductosProvider(consulta)),
          alReintentar: () =>
              ref.invalidate(reporteDeProductosProvider(consulta)),
          contenido: (reporte) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Tabla(
                titulo: 'Más vendidos',
                columnas: const ['Producto', 'Cantidad vendida'],
                filas: [
                  for (final producto in reporte.masVendidos)
                    [producto.nombre, '${producto.cantidadVendida}'],
                ],
                vacio: 'No hay productos vendidos en el rango.',
              ),
              _Tabla(
                titulo: 'Stock bajo (existencia actual)',
                columnas: const ['Producto', 'Existencia', 'Mínimo'],
                filas: [
                  for (final producto in reporte.stockBajo)
                    [
                      'Producto ${producto.productoId}',
                      '${producto.existencia}',
                      '${producto.stockMinimo}',
                    ],
                ],
                vacio: 'No hay productos en stock bajo.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Piezas comunes
// ---------------------------------------------------------------------------

/// Número grande con su etiqueta, tal como lo manda el backend.
class _Total extends StatelessWidget {
  const _Total(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(VetcatEspaciado.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(valor, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: VetcatEspaciado.xs),
          Text(etiqueta, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  );
}

/// Tabla del reporte; sin filas dice qué falta en vez de dejar el hueco.
class _Tabla extends StatelessWidget {
  const _Tabla({
    required this.titulo,
    required this.columnas,
    required this.filas,
    required this.vacio,
  });

  final String titulo;
  final List<String> columnas;
  final List<List<String>> filas;
  final String vacio;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: VetcatEspaciado.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: VetcatEspaciado.s),
        if (filas.isEmpty)
          Text(vacio)
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final columna in columnas)
                    DataColumn(label: Text(columna)),
                ],
                rows: [
                  for (final fila in filas)
                    DataRow(
                      cells: [for (final celda in fila) DataCell(Text(celda))],
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
