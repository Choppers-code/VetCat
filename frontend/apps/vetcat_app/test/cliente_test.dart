import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/navegacion/destinos.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;

  setUp(() {
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
  });

  String ubicacion(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

  testWidgets('la vista de cliente tiene barra inferior con cuatro secciones', (
    tester,
  ) async {
    await e.entrar(tester);

    for (final etiqueta in ['Inicio', 'Mascotas', 'Citas', 'Perfil']) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(etiqueta),
        ),
        findsOneWidget,
        reason: etiqueta,
      );
    }
    expect(find.text('Vista de cliente'), findsOneWidget);
  });

  testWidgets('cada sección sin backend dice «Próximamente»', (tester) async {
    await e.entrar(tester);

    for (final (etiqueta, ruta) in [
      ('Mascotas', Rutas.clienteMascotas),
      ('Citas', Rutas.clienteCitas),
      ('Perfil', Rutas.clientePerfil),
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(etiqueta),
        ),
      );
      await tester.pumpAndSettle();

      expect(ubicacion(tester), ruta);
      expect(find.text('Próximamente'), findsOneWidget, reason: etiqueta);
    }
  });

  testWidgets('Inicio vuelve a la pantalla de inicio', (tester) async {
    await e.entrar(tester);
    await tester.tap(find.text('Citas'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();

    expect(ubicacion(tester), Rutas.cliente);
    expect(find.text('Vista de cliente'), findsOneWidget);
  });

  testWidgets('«atrás» fuera de Inicio lleva a Inicio sin salir', (
    tester,
  ) async {
    var salidas = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (llamada) async {
        if (llamada.method == 'SystemNavigator.pop') salidas++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await e.entrar(tester);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(ubicacion(tester), Rutas.cliente);
    expect(find.text('Vista de cliente'), findsOneWidget);
    expect(salidas, 0);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(salidas, 1);
  });

  testWidgets('la vista profesional no muestra esa barra', (tester) async {
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['veterinario']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['veterinario']);

    await e.entrar(tester);

    expect(find.byType(NavigationBar), findsNothing);
  });
}
