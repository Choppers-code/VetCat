import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_plan.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirMiPlan(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Mi plan'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('muestra vigencia, funciones y uso de límites', (tester) async {
    await abrirMiPlan(tester);

    expect(find.text('Básico'), findsOneWidget);
    expect(find.text('Vigente hasta: 31/12/2026'), findsOneWidget);
    expect(find.text('Días restantes: 24'), findsOneWidget);
    expect(find.text('Vigente'), findsOneWidget);
    expect(find.text('Ventas'), findsOneWidget);
    expect(find.text('4 / 10'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('avisa durante el periodo de gracia', (tester) async {
    e.plan.respuesta = planDeClinica(
      vigencia: const VigenciaDePlan(
        hasta: '2026-12-31',
        diasRestantes: 2,
        enGracia: true,
        vencida: false,
      ),
    );

    await abrirMiPlan(tester);

    expect(find.text('En gracia'), findsOneWidget);
    expect(find.textContaining('periodo de gracia'), findsOneWidget);
  });

  testWidgets('avisa cuando el plan venció', (tester) async {
    e.plan.respuesta = planDeClinica(
      vigencia: const VigenciaDePlan(
        hasta: '2026-12-01',
        diasRestantes: 0,
        enGracia: false,
        vencida: true,
      ),
    );

    await abrirMiPlan(tester);

    expect(find.text('Vencido'), findsOneWidget);
    expect(find.textContaining('El plan venció'), findsOneWidget);
  });

  testWidgets('si falla, ofrece reintentar', (tester) async {
    e.plan.error = errorDeApi(500, 'boom');

    await abrirMiPlan(tester);

    expect(find.text('Reintentar'), findsOneWidget);
  });
}
