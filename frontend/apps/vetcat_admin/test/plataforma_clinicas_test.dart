import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirClinicas(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa();
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Clínicas (plataforma)'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista clínicas con plan, vigencia y uso', (tester) async {
    await abrirClinicas(tester);

    expect(find.text('Clínica Uno'), findsOneWidget);
    expect(
      find.text('Plan: Básico · Vigente hasta: 31/12/2026'),
      findsOneWidget,
    );
    expect(
      find.text('Personal activo: 3 · Mascotas activas: 8'),
      findsOneWidget,
    );
  });

  testWidgets('asigna un plan a una clínica', (tester) async {
    e.plataforma.catalogoDePlanes = [
      planDePlataforma(1, 'Básico'),
      planDePlataforma(2, 'Premium'),
    ];
    await abrirClinicas(tester);

    await tester.tap(find.text('Asignar plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Premium').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asignar'));
    await tester.pumpAndSettle();

    expect(e.plataforma.planesAsignados.single, (1, 2));
    expect(find.textContaining('Plan Premium asignado'), findsOneWidget);
  });

  testWidgets('registra un pago y muestra la vigencia resultante', (
    tester,
  ) async {
    await abrirClinicas(tester);

    await tester.tap(find.text('Registrar pago'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '150.50');
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();

    final (clinicaId, pago) = e.plataforma.pagos.single;
    expect(clinicaId, 1);
    expect(pago.monto, 150.5);
    expect(find.textContaining('Pago registrado'), findsOneWidget);
  });

  testWidgets('si la lista falla, ofrece reintentar', (tester) async {
    e.plataforma.errorAlListarClinicas = errorDeApi(500, 'boom');

    await abrirClinicas(tester);

    expect(find.text('Reintentar'), findsOneWidget);
  });
}
