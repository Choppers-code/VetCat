import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/features/caja/caja.dart';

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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          miPlanProvider.overrideWith(
            (ref) async => planDeClinica(funciones: const ['reportes']),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: PantallaDeCaja())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('La caja no está incluida en el plan de tu clínica.'),
      findsOneWidget,
    );
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('el administrador crea un concepto con precio exacto', (
    tester,
  ) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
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

  testWidgets('recepción consulta conceptos pero no los edita', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );

    expect(find.text('Consulta'), findsOneWidget);
    expect(find.text('Nuevo concepto'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });
}
