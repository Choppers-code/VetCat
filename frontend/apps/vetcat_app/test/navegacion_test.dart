import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

  group('router', () {
    testWidgets('arranca en la vista de veterinario', (tester) async {
      await abrirRouter(tester, crearRouter());

      expect(find.text('Vista profesional'), findsOneWidget);
    });

    testWidgets('el árbol de cliente abre su inicio', (tester) async {
      await abrirRouter(tester, crearRouter(rutaInicial: Rutas.cliente));

      expect(find.text('Vista de cliente'), findsOneWidget);
      expect(find.text('Vista profesional'), findsNothing);
    });

    testWidgets('se pasa de un árbol a otro sin dejar el anterior', (
      tester,
    ) async {
      final router = await abrirRouter(tester, crearRouter());

      router.go(Rutas.cliente);
      await tester.pumpAndSettle();

      expect(find.text('Vista de cliente'), findsOneWidget);
      expect(router.canPop(), isFalse);

      router.go(Rutas.veterinario);
      await tester.pumpAndSettle();
      expect(find.text('Vista profesional'), findsOneWidget);
    });

    testWidgets('respeta la redirección que se le pase', (tester) async {
      await abrirRouter(tester, crearRouter(redirect: (_, _) => Rutas.cliente));

      expect(find.text('Vista de cliente'), findsOneWidget);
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
