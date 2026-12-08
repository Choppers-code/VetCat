import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/inicio.dart';
import 'package:vetcat_app/features/cliente/pedir_cita.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

CitaPortalResponse cita(int id, DateTime inicio) => CitaPortalResponse(
  id: id,
  mascotaId: 9,
  mascotaNombre: 'Luna',
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: EstadoDeCita.confirmada,
  tipo: 'CONSULTORIO',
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

  Future<void> entrar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await e.entrar(tester);
  }

  Finder enInicio(Finder buscado) =>
      find.descendant(of: find.byType(InicioDeCliente), matching: buscado);

  group('inicio del cliente', () {
    testWidgets('muestra la clínica, el saludo, una próxima cita y mascotas', (
      tester,
    ) async {
      portal.citasDe = [cita(1, DateTime.utc(2026, 12, 4, 9, 30))];
      await entrar(tester);

      expect(enInicio(find.text('Clínica 1')), findsOneWidget);
      expect(find.text('Hola, te damos la bienvenida'), findsOneWidget);
      expect(find.text('Ver mascotas'), findsOneWidget);
      expect(find.text('Ver citas'), findsOneWidget);
      expect(find.text('Pedir cita'), findsOneWidget);
      // Luna aparece en la cita y en el resumen de mascotas.
      expect(find.text('Luna'), findsNWidgets(2));
      expect(find.textContaining('vie 4 dic · 09:30'), findsOneWidget);
      expect(find.textContaining('Confirmada'), findsOneWidget);
      expect(find.text('Toby'), findsOneWidget);
    });

    testWidgets('las tarjetas de acceso llevan a Mascotas y a Citas', (
      tester,
    ) async {
      await entrar(tester);

      await tester.tap(find.text('Ver mascotas'));
      await tester.pumpAndSettle();
      expect(ubicacion(tester), Rutas.clienteMascotas);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Inicio'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver citas'));
      await tester.pumpAndSettle();
      expect(ubicacion(tester), Rutas.clienteCitas);
    });

    testWidgets('sin citas ni mascotas lo dice, sin inventar datos', (
      tester,
    ) async {
      portal
        ..lista = []
        ..citasDe = [];
      await entrar(tester);

      expect(find.text('No tienes citas próximas.'), findsOneWidget);
      // #469: ya está vinculado; un código no le serviría.
      expect(
        find.text(
          'Todavía no vemos mascotas a tu nombre en esta clínica. '
          'Pregunta en la clínica para que las registren o revisen tu cuenta.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('código'), findsNothing);
      expect(find.text('Luna'), findsNothing);
    });

    testWidgets('un 500 no filtra el texto del backend y deja reintentar', (
      tester,
    ) async {
      portal
        ..error = errorDeApi(500, 'NullPointerException en PortalService')
        ..citasDe = [cita(1, DateTime.utc(2026, 12, 4, 9, 30))];
      await entrar(tester);

      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsNWidgets(2));

      portal.error = null;
      await tester.tap(find.text('Reintentar').first);
      await tester.pumpAndSettle();

      // Las citas ya cargaron; las mascotas siguen en error.
      expect(find.textContaining('09:30'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Toby'), findsOneWidget);
    });

    testWidgets('«Pedir cita» abre la pantalla completa del portal', (
      tester,
    ) async {
      await entrar(tester);

      await tester.tap(find.text('Pedir cita'));
      await tester.pumpAndSettle();

      expect(find.byType(PantallaPedirCita), findsOneWidget);
      // Se abre fuera de la barra del portal.
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('«Pedir cita» es del cliente, no de la vista profesional', (
      tester,
    ) async {
      e.repositorio
        ..lista = [
          clinica(1, roles: const ['veterinario', 'cliente']),
        ]
        ..alAbrir[1] = sesionDe(1, roles: const ['veterinario', 'cliente']);
      await entrar(tester);

      expect(find.text('Pedir cita'), findsNothing);

      await tocarMenu(tester, 'Cambiar de vista');
      await tester.pumpAndSettle();

      expect(find.text('Pedir cita'), findsOneWidget);
    });

    testWidgets('un 422 sí muestra el mensaje del plan', (tester) async {
      portal.error = errorDeApi(422, 'Tu clínica no incluye el portal.');
      await entrar(tester);

      expect(find.text('Tu clínica no incluye el portal.'), findsNWidgets(2));
    });
  });
}
