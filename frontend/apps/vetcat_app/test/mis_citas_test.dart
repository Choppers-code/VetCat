import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

CitaPortalResponse cita(
  int id,
  DateTime inicio, {
  EstadoDeCita estado = EstadoDeCita.confirmada,
  String? tipo = 'CONSULTORIO',
  String? motivo,
}) => CitaPortalResponse(
  id: id,
  mascotaId: 9,
  mascotaNombre: 'Luna',
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: estado,
  tipo: tipo,
  motivo: motivo,
);

void main() {
  late Entorno e;
  late PortalFalso portal;

  setUp(() {
    portal = PortalFalso();
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra.add(repositorioDelPortalProvider.overrideWithValue(portal));
  });

  Future<void> irACitas(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Citas'),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('mis citas (POR-002)', () {
    testWidgets('abre en «Próximas» y muestra hora de la clínica y estado', (
      tester,
    ) async {
      portal.citasDe = [
        cita(
          1,
          DateTime.utc(2026, 12, 4, 9, 30),
          estado: EstadoDeCita.pendiente,
          motivo: 'Vacuna anual',
        ),
      ];
      await irACitas(tester);

      expect(portal.pedidas, [true]);
      expect(find.text('vie 4 dic · 09:30'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Vacuna anual'), findsOneWidget);
      expect(find.text('Pendiente de confirmar'), findsOneWidget);
      expect(find.text('Próximamente'), findsNothing);
    });

    testWidgets('«Historial» pide todas las citas y la cancelada lo dice', (
      tester,
    ) async {
      portal.citasDe = [
        cita(
          2,
          DateTime.utc(2026, 11, 20, 16),
          estado: EstadoDeCita.cancelada,
          tipo: 'DOMICILIO',
        ),
      ];
      await irACitas(tester);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();

      expect(portal.pedidas, [true, false]);
      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('A domicilio'), findsOneWidget);
    });

    testWidgets('sin citas dice que no hay, según la pestaña', (tester) async {
      await irACitas(tester);
      expect(find.text('No tienes citas próximas.'), findsOneWidget);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes citas.'), findsOneWidget);
    });

    testWidgets('un 422 muestra el mensaje del plan; un 500, texto fijo', (
      tester,
    ) async {
      portal.error = errorDeApi(422, 'Tu clínica no incluye el portal.');
      await irACitas(tester);
      expect(find.text('Tu clínica no incluye el portal.'), findsOneWidget);

      portal.error = errorDeApi(500, 'NullPointerException en PortalService');
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
