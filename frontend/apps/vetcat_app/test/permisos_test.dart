import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/inicio_del_cliente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_app/navegacion/permisos.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  void conRoles(List<String> roles) => e.repositorio
    ..lista = [clinica(1, roles: roles)]
    ..alAbrir[1] = sesionDe(1, roles: roles);

  Future<void> irA(WidgetTester tester, String ruta) async {
    GoRouter.of(tester.element(find.byType(AppBar))).go(ruta);
    await tester.pumpAndSettle();
  }

  Future<void> atras(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  final sinPermiso = find.text('No tienes permiso');

  test('cada árbol solo admite los roles de su vista', () {
    for (final rol in ['clinica_admin', 'veterinario', 'recepcionista']) {
      expect(puedeVer([rol], Rutas.veterinario), isTrue, reason: rol);
      expect(puedeVer([rol], Rutas.mascota(1)), isTrue, reason: rol);
      expect(puedeVer([rol], Rutas.cliente), isFalse, reason: rol);
    }
    expect(puedeVer(['cliente'], Rutas.cliente), isTrue);
    expect(puedeVer(['cliente'], Rutas.mascota(1)), isFalse);
    expect(puedeVer(['veterinario'], '/otra'), isFalse);
    expect(puedeVer(const [], Rutas.veterinario), isFalse);
  });

  testWidgets('un cliente no abre una ruta del personal', (tester) async {
    conRoles(const ['cliente']);
    await e.entrar(tester);

    await irA(tester, Rutas.mascota(1));

    expect(sinPermiso, findsOneWidget);
    expect(find.text('Vista profesional'), findsNothing);
  });

  testWidgets('el personal no abre la vista de cliente', (tester) async {
    await e.entrar(tester);

    await irA(tester, Rutas.cliente);

    expect(sinPermiso, findsOneWidget);
    expect(find.byType(InicioDeCliente), findsNothing);
  });

  testWidgets('«Ir al inicio» devuelve a la vista propia', (tester) async {
    conRoles(const ['cliente']);
    await e.entrar(tester);
    await irA(tester, Rutas.veterinario);

    await tester.tap(find.text('Ir al inicio'));
    await tester.pumpAndSettle();

    expect(find.byType(InicioDeCliente), findsOneWidget);
    expect(sinPermiso, findsNothing);
  });

  testWidgets('«atrás» devuelve al inicio sin fallar', (tester) async {
    await e.entrar(tester);
    await irA(tester, Rutas.cliente);

    await atras(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Vista profesional'), findsOneWidget);
  });

  testWidgets('«atrás» con el menú abierto solo cierra el menú', (
    tester,
  ) async {
    await e.entrar(tester);
    await irA(tester, Rutas.cliente);
    await tester.tap(menu);
    await tester.pumpAndSettle();

    await atras(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Cerrar sesión'), findsNothing);
    expect(sinPermiso, findsOneWidget);
  });

  testWidgets('una ruta que no existe no muestra un error técnico', (
    tester,
  ) async {
    await e.entrar(tester);

    for (final ruta in ['/no-existe', '${Rutas.veterinario}/no-existe']) {
      await irA(tester, ruta);
      expect(sinPermiso, findsOneWidget, reason: ruta);

      await tester.tap(find.text('Ir al inicio'));
      await tester.pumpAndSettle();
      expect(find.text('Vista profesional'), findsOneWidget, reason: ruta);
    }
  });

  testWidgets('si cambian los roles se recalcula la vista y el menú', (
    tester,
  ) async {
    conRoles(const ['veterinario', 'cliente']);
    await e.entrar(tester);
    e.repositorio.alAbrir[1] = sesionDe(1, roles: const ['cliente']);

    final contenedor = ProviderScope.containerOf(
      tester.element(find.byType(AppBar)),
    );
    await contenedor.read(clinicaProvider.notifier).reabrir();
    await tester.pumpAndSettle();

    expect(sinPermiso, findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Cambiar de vista'), findsNothing);
    await atras(tester);
    await tester.tap(find.text('Ir al inicio'));
    await tester.pumpAndSettle();
    expect(find.byType(InicioDeCliente), findsOneWidget);
  });
}
