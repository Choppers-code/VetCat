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

  testWidgets('sin la función ventas no se muestra la caja', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      funciones: const ['ventas'],
      funcionesDelPlan: const ['reportes'],
    );

    expect(
      find.text('La caja no está incluida en el plan de tu clínica.'),
      findsOneWidget,
    );
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('recepción no consulta /clinica/plan y la caja funciona', (
    tester,
  ) async {
    entorno.plan.error = errorDeApi(403, 'solo para el administrador');
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );

    expect(entorno.plan.llamadas, 0);
    await abrirPestana(tester, 'Conceptos');
    expect(find.text('Consulta'), findsOneWidget);
  });

  testWidgets('el administrador crea un concepto con precio exacto', (
    tester,
  ) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await abrirPestana(tester, 'Conceptos');
    expect(find.text('Consulta'), findsOneWidget);

    await tester.tap(find.text('Nuevo concepto'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Baño',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio'),
      '150.50',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final creado = caja.conceptosCreados.single;
    expect(creado.nombre, 'Baño');
    expect(creado.precio, const Dinero.centavos(15050));
  });

  testWidgets('el administrador edita y desactiva un concepto', (tester) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await abrirPestana(tester, 'Conceptos');

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Concepto activo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final editado = caja.conceptosEditados.single;
    expect(editado.$1, 1);
    expect(editado.$2.nombre, 'Consulta');
    expect(editado.$2.activo, isFalse);
  });

  testWidgets('recepción consulta conceptos pero no los edita', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );
    await abrirPestana(tester, 'Conceptos');

    expect(find.text('Consulta'), findsOneWidget);
    expect(find.text('Nuevo concepto'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });
}
