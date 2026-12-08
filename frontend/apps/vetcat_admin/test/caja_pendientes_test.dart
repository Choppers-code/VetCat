import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';

import 'apoyo.dart';
import 'caja_apoyo.dart';

void main() {
  late Entorno entorno;
  late RepositorioDeCajaFalso caja;
  setUp(() {
    entorno = Entorno();
    caja = RepositorioDeCajaFalso();
  });

  Future<void> abrirCargos(
    WidgetTester tester, {
    Set<String> roles = const {'clinica_admin'},
  }) async {
    await abrirCaja(tester, entorno: entorno, caja: caja, roles: roles);
    await abrirPestana(tester, 'Cargos pendientes');
  }

  testWidgets('lista mascota, propietario, concepto, importe, origen y fecha', (
    tester,
  ) async {
    caja.cargos = [
      cargoDePrueba(
        1,
        concepto: 'Vacuna antirrábica',
        importe: const Dinero.centavos(25000),
        mascotaId: 4,
        propietarioId: 3,
      ),
      cargoDePrueba(
        2,
        origen: 'RECEPCION',
        concepto: 'Consulta general',
        importe: const Dinero.centavos(40000),
        mascotaId: 5,
        propietarioId: 3,
      ),
    ];
    await abrirCargos(tester);

    expect(find.text('Vacuna antirrábica'), findsOneWidget);
    expect(find.text('Consulta general'), findsOneWidget);
    expect(find.text(r'$250.00'), findsOneWidget);
    expect(find.text(r'$400.00'), findsOneWidget);
    expect(find.text('Vacuna'), findsOneWidget);
    expect(find.text('Recepción'), findsOneWidget);
    expect(find.textContaining('Mascota #4'), findsOneWidget);
    expect(find.textContaining('Mascota #5'), findsOneWidget);
    expect(find.textContaining('Propietario #3'), findsNWidgets(2));
    expect(
      find.textContaining(fechaYHora('2026-12-07T10:30:00Z')),
      findsNWidgets(2),
    );
  });

  testWidgets('filtra por propietario y mascota', (tester) async {
    caja.cargos = [
      cargoDePrueba(1, mascotaId: 4, propietarioId: 3),
      cargoDePrueba(2, mascotaId: 5, propietarioId: 3),
    ];
    await abrirCargos(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Propietario (id)'),
      '3',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Mascota (id)'), '4');
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    final filtros = caja.filtrosDeCargosPedidos.last;
    expect(filtros.propietarioId, 3);
    expect(filtros.mascotaId, 4);
    expect(find.text('Vacuna antirrábica'), findsOneWidget);
  });

  testWidgets('limpiar vuelve a pedir todos los cargos', (tester) async {
    await abrirCargos(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Propietario (id)'),
      '3',
    );
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();
    expect(caja.filtrosDeCargosPedidos.last.propietarioId, 3);

    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();

    final filtros = caja.filtrosDeCargosPedidos.last;
    expect(filtros.propietarioId, isNull);
    expect(filtros.mascotaId, isNull);
  });

  testWidgets('un filtro no numérico no consulta', (tester) async {
    await abrirCargos(tester);
    final consultas = caja.filtrosDeCargosPedidos.length;

    await tester.enterText(
      find.widgetWithText(TextField, 'Propietario (id)'),
      'abc',
    );
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(
      find.text('El propietario y la mascota van por id numérico.'),
      findsOneWidget,
    );
    expect(caja.filtrosDeCargosPedidos.length, consultas);
  });

  testWidgets('sin cargos explica el vacío', (tester) async {
    await abrirCargos(tester);

    expect(find.textContaining('No hay cargos pendientes'), findsOneWidget);
  });

  testWidgets('si falla muestra el error y reintenta', (tester) async {
    caja.errorAlListarCargos = errorDeApi(503, 'detalle interno');
    await abrirCargos(tester);

    expect(
      find.text('El servidor tuvo un problema. Inténtalo más tarde.'),
      findsOneWidget,
    );

    caja.errorAlListarCargos = null;
    caja.cargos = [cargoDePrueba(1)];
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Vacuna antirrábica'), findsOneWidget);
  });

  testWidgets('un 403 muestra el texto fijo de la consola', (tester) async {
    caja.errorAlListarCargos = errorDeApi(403, 'detalle interno');
    await abrirCargos(tester);

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
  });

  testWidgets('recepción ve los cargos pendientes', (tester) async {
    caja.cargos = [cargoDePrueba(1)];
    await abrirCargos(tester, roles: const {'recepcionista'});

    expect(find.text('Vacuna antirrábica'), findsOneWidget);
  });

  testWidgets('sin la función ventas no hay cargos pendientes', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      funcionesDelPlan: const ['reportes'],
    );

    expect(
      find.text('La caja no está incluida en el plan de tu clínica.'),
      findsOneWidget,
    );
    expect(find.text('Cargos pendientes'), findsNothing);
  });

  testWidgets('abre un cargo, lo cobra y refresca la lista', (tester) async {
    caja.cargos = [cargoDePrueba(1)];
    caja.fichas[1] = ticketDePrueba(1, propietarioId: 3);
    await abrirCargos(tester);

    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo recibido'),
      '500',
    );
    await tester.pump();
    await tester.tap(find.text('Cobrar y emitir folio'));
    await tester.pumpAndSettle();

    expect(caja.cobros.single.$1, 1);
    expect(find.text('Ticket #7'), findsWidgets);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    // Primero sale el aviso del cobro; el de la lista va detrás en la cola.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(caja.cargos, isEmpty);
    expect(find.textContaining('ya no está pendiente'), findsOneWidget);
  });

  testWidgets('si el cargo ya no está pendiente lo explica al cerrar', (
    tester,
  ) async {
    caja.cargos = [cargoDePrueba(1)];
    caja.fichas[1] = ticketDePrueba(
      1,
      folio: 7,
      estado: 'PAGADO',
      recibido: const Dinero.centavos(50000),
      cambio: const Dinero.centavos(25000),
    );
    await abrirCargos(tester);

    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();
    expect(find.text('Pagado'), findsOneWidget);
    expect(find.text('Cobrar y emitir folio'), findsNothing);

    // Otra sesión lo cobró mientras el detalle estaba abierto.
    caja.cargos = [];
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('ya no está pendiente'), findsOneWidget);
  });

  testWidgets('si el cargo cambió al cobrar, recarga la ficha y muestra el '
      'rechazo', (tester) async {
    caja.cargos = [cargoDePrueba(1)];
    caja.fichas[1] = ticketDePrueba(1);
    await abrirCargos(tester);

    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();

    // Otra sesión lo cobró mientras el detalle estaba abierto.
    caja.fichas[1] = ticketDePrueba(1, folio: 9, estado: 'PAGADO');
    caja.errorAlCobrar = errorDeApi(409, 'El ticket ya no está en borrador');

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo recibido'),
      '500',
    );
    await tester.pump();
    await tester.tap(find.text('Cobrar y emitir folio'));
    await tester.pumpAndSettle();

    expect(find.text('El ticket ya no está en borrador'), findsOneWidget);
    expect(find.text('Pagado'), findsOneWidget);
    expect(find.text('Cobrar y emitir folio'), findsNothing);
  });
}
