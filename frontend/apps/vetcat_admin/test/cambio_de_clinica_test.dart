import 'package:flutter_test/flutter_test.dart';

import 'agenda_apoyo.dart';
import 'apoyo.dart';

void main() {
  late Entorno e;
  late AgendaFalsa agenda;
  setUp(() {
    e = Entorno();
    agenda = AgendaFalsa(e);
  });

  testWidgets('al cambiar de clínica la pantalla abierta no pide más datos', (
    tester,
  ) async {
    await abrirAgenda(tester, e, agenda, clinicas: 2);
    final pedidas = agenda.consultas.length;
    final planes = e.plan.llamadas;
    expect(pedidas, greaterThan(0));

    await tester.tap(find.text('Cambiar de clínica'));
    await tester.pumpAndSettle();

    // Sin clínica activa no hay token de clínica: cualquier petición que
    // saliera aquí sería un 401 inútil.
    expect(agenda.consultas.length, pedidas);
    expect(e.plan.llamadas, planes);
    expect(find.text('Entrar'), findsNWidgets(2));
  });
}
