import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/inicio_del_cliente.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_app/navegacion/router.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<GoRouter> abrirRouter(WidgetTester tester, GoRouter router) async {
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: e.overrides,
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: router,
          builder: (_, hijo) => Material(child: hijo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  String ubicacion(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Text).first)).state.uri.path;

  group('router', () {
    testWidgets('arranca en la vista de veterinario', (tester) async {
      await abrirRouter(tester, crearRouter());

      expect(find.text('Vista profesional'), findsOneWidget);
    });

    testWidgets('el árbol de cliente abre su inicio', (tester) async {
      await abrirRouter(tester, crearRouter(rutaInicial: Rutas.cliente));

      expect(find.byType(InicioDeCliente), findsOneWidget);
      expect(find.text('Vista profesional'), findsNothing);
    });

    testWidgets('se pasa de un árbol a otro sin dejar el anterior', (
      tester,
    ) async {
      final router = await abrirRouter(tester, crearRouter());

      router.go(Rutas.cliente);
      await tester.pumpAndSettle();

      expect(find.byType(InicioDeCliente), findsOneWidget);
      expect(router.canPop(), isFalse);

      router.go(Rutas.veterinario);
      await tester.pumpAndSettle();
      expect(find.text('Vista profesional'), findsOneWidget);
    });

    testWidgets('respeta la redirección que se le pase', (tester) async {
      await abrirRouter(tester, crearRouter(redirect: (_, _) => Rutas.cliente));

      expect(find.byType(InicioDeCliente), findsOneWidget);
    });
  });

  group('en la app', () {
    void dosRoles() => e.repositorio
      ..lista = [
        clinica(1, roles: const ['veterinario', 'cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['veterinario', 'cliente']);

    testWidgets('«atrás» no regresa a la otra vista', (tester) async {
      dosRoles();
      await e.entrar(tester);
      await tocarMenu(tester, 'Cambiar de vista');
      expect(ubicacion(tester), Rutas.cliente);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(InicioDeCliente), findsOneWidget);
      expect(find.text('Vista profesional'), findsNothing);
    });

    testWidgets('una ruta de la otra vista devuelve a la actual', (
      tester,
    ) async {
      dosRoles();
      await e.entrar(tester);

      GoRouter.of(tester.element(find.text('Vista profesional')))
          .go(Rutas.cliente);
      await tester.pumpAndSettle();

      expect(find.byType(InicioDeCliente), findsNothing);
      expect(ubicacion(tester), Rutas.veterinario);
    });

    testWidgets('volver a entrar empieza en la vista que toca', (tester) async {
      dosRoles();
      await e.entrar(tester);
      await tocarMenu(tester, 'Cambiar de vista');
      await tocarMenu(tester, 'Cerrar sesión');

      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();

      expect(find.text('Vista profesional'), findsOneWidget);
      expect(ubicacion(tester), Rutas.veterinario);
    });

    testWidgets('«atrás» en el acceso y en el selector sale de la app', (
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
      e.repositorio.lista = [clinica(1), clinica(2)];
      await e.abrir(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await e.entrar(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Elige tu clínica'), findsOneWidget);
      expect(salidas, 2);
    });
  });

  test('ninguna carpeta de vista importa a la otra', () {
    const vistas = {'veterinario': 'cliente', 'cliente': 'veterinario'};
    vistas.forEach((propia, ajena) {
      final archivos = Directory('lib/features/$propia')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      expect(archivos, isNotEmpty);
      for (final archivo in archivos) {
        final importa = RegExp(
          '^(import|export) .*\\b$ajena/',
          multiLine: true,
        ).hasMatch(archivo.readAsStringSync());
        expect(importa, isFalse, reason: '${archivo.path} importa $ajena');
      }
    });
  });
}
