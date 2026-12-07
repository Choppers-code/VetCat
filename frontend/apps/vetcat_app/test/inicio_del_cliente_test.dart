import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

CitaPortalResponse cita(
  int id,
  DateTime inicio, {
  EstadoDeCita estado = EstadoDeCita.confirmada,
  String? motivo,
}) => CitaPortalResponse(
  id: id,
  mascotaId: 9,
  mascotaNombre: 'Luna',
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: estado,
  tipo: 'CONSULTORIO',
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

  String ubicacion(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

  group('inicio del cliente', () {
    testWidgets('muestra sus mascotas y la cita que empieza antes', (
      tester,
    ) async {
      // El contrato no fija el orden de las próximas.
      portal.citasDe = [
        cita(2, DateTime.utc(2026, 12, 20, 16)),
        cita(
          1,
          DateTime.utc(2026, 12, 15, 10, 30),
          estado: EstadoDeCita.pendiente,
          motivo: 'Revisión',
        ),
      ];
      await e.entrar(tester);

      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Toby'), findsOneWidget);
      expect(portal.pedidas, [true]);
      expect(find.text('mar 15 dic · 10:30'), findsOneWidget);
      expect(find.text('Luna · Revisión'), findsOneWidget);
      expect(find.text('Pendiente de confirmar'), findsOneWidget);
      expect(find.text('dom 20 dic · 16:00'), findsNothing);
      expect(find.text('Ver mis citas (+1)'), findsOneWidget);
    });

    testWidgets('tocar una mascota abre su ficha', (tester) async {
      await e.entrar(tester);

      await tester.tap(find.bySemanticsLabel('Ver a Luna'));
      await tester.pumpAndSettle();

      expect(ubicacion(tester), Rutas.clienteMascota(9));
      expect(find.text('Raza: Siamés'), findsOneWidget);
    });

    testWidgets('«Ver mis citas» lleva a la sección Citas', (tester) async {
      portal.citasDe = [cita(1, DateTime.utc(2026, 12, 15, 10, 30))];
      await e.entrar(tester);

      await tester.tap(find.text('Ver mis citas'));
      await tester.pumpAndSettle();

      expect(ubicacion(tester), Rutas.clienteCitas);
    });

    testWidgets('sin citas próximas lo dice y no inventa ninguna', (
      tester,
    ) async {
      await e.entrar(tester);

      expect(find.text('No tienes citas próximas.'), findsOneWidget);
      expect(find.byIcon(Icons.event), findsNothing);
    });

    testWidgets('sin mascotas ofrece vincular con el código', (tester) async {
      portal.lista = [];
      await e.entrar(tester);

      expect(
        find.textContaining('Aún no tienes mascotas vinculadas'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tengo un código'));
      await tester.pumpAndSettle();

      expect(find.text('Vincular mi cuenta'), findsOneWidget);
    });

    testWidgets('un fallo se muestra en su sección y se reintenta', (
      tester,
    ) async {
      portal.error = errorDeApi(500, 'detalle interno');
      await e.entrar(tester);

      expect(find.text('detalle interno'), findsNothing);
      expect(find.text('Reintentar'), findsNWidgets(2));

      portal.error = null;
      await tester.tap(find.text('Reintentar').first);
      await tester.pumpAndSettle();

      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('un 422 del plan muestra el mensaje del backend', (
      tester,
    ) async {
      portal.error = errorDeApi(422, 'Tu clínica no tiene el portal');
      await e.entrar(tester);

      expect(find.text('Tu clínica no tiene el portal'), findsNWidgets(2));
    });
  });
}
