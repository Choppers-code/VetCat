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

  testWidgets('sin turno_caja se oculta la pestaña del turno', (tester) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);

    expect(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Turno de caja'),
      ),
      findsNothing,
    );
  });

  testWidgets('recepción abre el turno con su fondo', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
      funciones: const ['ventas', 'turno_caja'],
      funcionesDelPlan: const ['ventas', 'turno_caja'],
    );
    await abrirPestana(tester, 'Turno de caja');

    await tester.enterText(
      find.widgetWithText(TextField, 'Fondo inicial'),
      '500',
    );
    await tester.tap(find.text('Abrir turno'));
    await tester.pumpAndSettle();

    expect(caja.turnosAbiertos.single, const Dinero.centavos(50000));
  });

  testWidgets('recepción cierra el turno y ve el sobrante del arqueo', (
    tester,
  ) async {
    caja.turnoActual = turnoDePrueba(1);
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
      funciones: const ['ventas', 'turno_caja'],
      funcionesDelPlan: const ['ventas', 'turno_caja'],
    );
    await abrirPestana(tester, 'Turno de caja');
    expect(find.text('Turno #1'), findsOneWidget);
    expect(find.text('Abierto'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo contado'),
      '1300',
    );
    await tester.tap(find.text('Cerrar turno'));
    await tester.pumpAndSettle();

    expect(caja.turnosCerrados.single, const Dinero.centavos(130000));
    expect(find.text('Esperado (fondo + cobros)'), findsOneWidget);
    expect(find.text('\$1,250.00'), findsOneWidget);
    expect(find.text('\$50.00'), findsOneWidget);
    expect(find.textContaining('Sobrante'), findsOneWidget);
  });

  testWidgets('el arqueo marca el faltante', (tester) async {
    caja.turnoActual = turnoDePrueba(1);
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
      funciones: const ['ventas', 'turno_caja'],
      funcionesDelPlan: const ['ventas', 'turno_caja'],
    );
    await abrirPestana(tester, 'Turno de caja');

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo contado'),
      '1200',
    );
    await tester.tap(find.text('Cerrar turno'));
    await tester.pumpAndSettle();

    expect(find.text('-\$50.00'), findsOneWidget);
    expect(find.textContaining('Faltante'), findsOneWidget);
  });

  testWidgets(
    'el administrador consulta el turno pero no lo abre ni lo cierra',
    (tester) async {
      caja.turnoActual = turnoDePrueba(1);
      await abrirCaja(
        tester,
        entorno: entorno,
        caja: caja,
        funciones: const ['ventas', 'turno_caja'],
        funcionesDelPlan: const ['ventas', 'turno_caja'],
      );
      await abrirPestana(tester, 'Turno de caja');

      expect(find.text('Turno #1'), findsOneWidget);
      expect(find.text('Cerrar turno'), findsNothing);
      expect(find.text('Abrir turno'), findsNothing);
      expect(find.text('Consultar un turno y su arqueo'), findsOneWidget);
    },
  );
}
