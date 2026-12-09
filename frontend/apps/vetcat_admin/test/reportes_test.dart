import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_reporte.dart';
import 'package:vetcat_admin/datos/proveedores_de_reportes.dart';
import 'package:vetcat_admin/datos/repositorio_de_reportes.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/router.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

class RepositorioDeReportesFalso implements RepositorioDeReportes {
  ReporteDeCitas respuestaDeCitas = const ReporteDeCitas(
    total: 3,
    porEstado: [
      ConteoPorEstado(estado: 'PENDIENTE', citas: 1, porcentaje: 33.33),
      ConteoPorEstado(estado: 'CONFIRMADA', citas: 1, porcentaje: 33.33),
      ConteoPorEstado(estado: 'ATENDIDA', citas: 1, porcentaje: 33.34),
      ConteoPorEstado(estado: 'NO_ASISTIO', citas: 0, porcentaje: 0),
      ConteoPorEstado(estado: 'CANCELADA', citas: 0, porcentaje: 0),
    ],
    porVeterinario: [
      ConteoPorVeterinario(veterinarioId: 7, citas: 2),
      ConteoPorVeterinario(veterinarioId: 8, citas: 1),
    ],
  );
  ReporteDeVentas respuestaDeVentas = const ReporteDeVentas(
    tickets: 2,
    total: 250.50,
    porDia: [
      VentaDelDia(dia: '2026-12-01', tickets: 1, total: 100),
      VentaDelDia(dia: '2026-12-02', tickets: 1, total: 150.50),
    ],
  );
  ReporteDeVacunas respuestaDeVacunas = const ReporteDeVacunas(
    porVacuna: [DosisPorVacuna(vacunaId: 1, nombre: 'Rabia', dosis: 4)],
  );
  ReporteDeProductos respuestaDeProductos = const ReporteDeProductos(
    masVendidos: [
      ProductoVendido(productoId: 1, nombre: 'Alimento', cantidadVendida: 3),
    ],
    stockBajo: [
      ProductoEnStockBajo(productoId: 2, existencia: 1, stockMinimo: 2),
    ],
  );
  List<VeterinarioResponse> listaDeVeterinarios = const [
    VeterinarioResponse(id: 7, keycloakId: 'kc-7', nombre: 'Dra. Ana'),
    VeterinarioResponse(id: 8, keycloakId: 'kc-8'),
  ];
  Object? error;

  final List<ConsultaDeCitas> consultasDeCitas = [];

  @override
  Future<ReporteDeCitas> citas({
    required String desde,
    required String hasta,
    int? veterinarioId,
  }) async {
    consultasDeCitas.add((
      desde: desde,
      hasta: hasta,
      veterinarioId: veterinarioId,
    ));
    if (error != null) throw error!;
    return respuestaDeCitas;
  }

  @override
  Future<ReporteDeVentas> ventas({
    required String desde,
    required String hasta,
  }) async {
    if (error != null) throw error!;
    return respuestaDeVentas;
  }

  @override
  Future<ReporteDeVacunas> vacunas({
    required String desde,
    required String hasta,
  }) async {
    if (error != null) throw error!;
    return respuestaDeVacunas;
  }

  @override
  Future<ReporteDeProductos> productos({
    required String desde,
    required String hasta,
  }) async {
    if (error != null) throw error!;
    return respuestaDeProductos;
  }

  @override
  Future<List<VeterinarioResponse>> veterinarios() async => listaDeVeterinarios;
}

void main() {
  late Entorno e;
  late RepositorioDeReportesFalso reportes;
  final ahora = DateTime(2026, 12, 7, 15, 30);

  setUp(() {
    e = Entorno();
    reportes = RepositorioDeReportesFalso();
  });

  Future<ProviderContainer> abrir(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...e.overrides,
          repositorioDeReportesProvider.overrideWithValue(reportes),
          ahoraProvider.overrideWithValue(ahora),
        ],
        child: const VetcatAdmin(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(VetcatAdmin)));
  }

  Future<ProviderContainer> abrirReportes(WidgetTester tester) async {
    final contenedor = await abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Reportes'),
      ),
    );
    await tester.pumpAndSettle();
    return contenedor;
  }

  testWidgets('muestra los cuatro reportes con los números del backend', (
    tester,
  ) async {
    e.plan.respuesta = planDeClinica(
      funciones: ['ventas', 'reportes', 'inventario'],
    );

    await abrirReportes(tester);

    expect(find.text('Total de citas'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('33.33 %'), findsNWidgets(2));
    expect(find.text('Dra. Ana'), findsOneWidget);
    expect(find.text('Veterinario 8'), findsOneWidget);

    await tester.tap(find.text('Ventas'));
    await tester.pumpAndSettle();
    expect(find.text('Tickets pagados'), findsOneWidget);
    expect(find.text('Total vendido'), findsOneWidget);
    expect(find.text('250.50'), findsOneWidget);
    expect(find.text('01/12/2026'), findsOneWidget);

    // «Vacunas» también es una sección del menú: se toca la pestaña.
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Vacunas')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rabia'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.text('Productos'));
    await tester.pumpAndSettle();
    expect(find.text('Alimento'), findsOneWidget);
    expect(find.text('Producto 2'), findsOneWidget);
  });

  testWidgets('pide el rango por defecto y lo cambia', (tester) async {
    final contenedor = await abrirReportes(tester);

    expect(contenedor.read(rangoDeReportesProvider), (
      desde: DateTime(2026, 11, 7),
      hasta: DateTime(2026, 12, 7),
    ));
    expect(reportes.consultasDeCitas.single, (
      desde: '2026-11-07',
      hasta: '2026-12-07',
      veterinarioId: null,
    ));
    expect(find.text('Del 07/11/2026 al 07/12/2026'), findsOneWidget);

    contenedor.read(rangoDeReportesProvider.notifier).cambiar((
      desde: DateTime(2026, 12, 1),
      hasta: DateTime(2026, 12, 31),
    ));
    await tester.pumpAndSettle();

    expect(reportes.consultasDeCitas.last, (
      desde: '2026-12-01',
      hasta: '2026-12-31',
      veterinarioId: null,
    ));
    expect(find.text('Del 01/12/2026 al 31/12/2026'), findsOneWidget);
  });

  testWidgets('filtra el reporte de citas por veterinario', (tester) async {
    await abrirReportes(tester);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dra. Ana').last);
    await tester.pumpAndSettle();

    expect(reportes.consultasDeCitas.last.veterinarioId, 7);
  });

  testWidgets('un plan sin reportes oculta el módulo y lo dice', (
    tester,
  ) async {
    e.plan.respuesta = planDeClinica(funciones: ['ventas']);

    final contenedor = await abrir(tester);
    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Reportes'),
      ),
      findsNothing,
    );

    contenedor.read(routerProvider).go(Rutas.reportes);
    await tester.pumpAndSettle();
    expect(find.textContaining('no incluye reportes'), findsOneWidget);
  });

  testWidgets('un rol que no es clinica_admin no ve reportes', (tester) async {
    e.sesiones.alAbrir[1] = sesionDe(1, roles: ['recepcionista']);

    final contenedor = await abrir(tester);

    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Reportes'),
      ),
      findsNothing,
    );
    contenedor.read(routerProvider).go(Rutas.reportes);
    await tester.pumpAndSettle();
    expect(find.text('No tienes permiso'), findsOneWidget);
  });

  testWidgets('un 403 se muestra y se puede reintentar', (tester) async {
    reportes.error = errorDeApi(403, 'No autorizado');

    await abrirReportes(tester);
    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    reportes.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Total de citas'), findsOneWidget);
  });

  testWidgets('un rango sin datos se dice como tal, no como error', (
    tester,
  ) async {
    reportes.respuestaDeCitas = const ReporteDeCitas(
      total: 0,
      porEstado: [],
      porVeterinario: [],
    );
    await abrirReportes(tester);
    expect(find.text('No hay citas en el rango.'), findsOneWidget);
  });
}
