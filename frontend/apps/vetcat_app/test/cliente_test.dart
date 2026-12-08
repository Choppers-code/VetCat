import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/navegacion/destinos.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

void main() {
  late Entorno e;

  setUp(() {
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra.add(repositorioDelPortalProvider.overrideWithValue(PortalFalso()));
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
    expect(find.text('Próximas citas'), findsOneWidget);
  });

  testWidgets('Perfil abre el perfil del cliente, no un «Próximamente»', (
    tester,
  ) async {
    await e.entrar(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Perfil'),
      ),
    );
    await tester.pumpAndSettle();

    expect(ubicacion(tester), Rutas.clientePerfil);
    expect(find.text('Cliente'), findsOneWidget);
    expect(find.text('Próximamente'), findsNothing);
  });

  testWidgets('Inicio vuelve a la pantalla de inicio', (tester) async {
    await e.entrar(tester);
    await tester.tap(find.text('Citas'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();

    expect(ubicacion(tester), Rutas.cliente);
    expect(find.text('Próximas citas'), findsOneWidget);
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
    expect(find.text('Próximas citas'), findsOneWidget);
    expect(salidas, 0);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(salidas, 1);
  });

  testWidgets('la vista profesional no muestra esas secciones', (tester) async {
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['veterinario']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['veterinario']);

    await e.entrar(tester);

    expect(find.text('Perfil'), findsNothing);
    expect(find.text('Mascotas'), findsNothing);
  });
}
