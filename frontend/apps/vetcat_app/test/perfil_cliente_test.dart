import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/cliente/perfil.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/veterinario/inicio.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

void main() {
  late Entorno e;

  setUp(() {
    e = Entorno();
    e.extra.add(repositorioDelPortalProvider.overrideWithValue(PortalFalso()));
  });

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await e.entrar(tester);
  }

  Future<void> irAPerfil(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Perfil'),
      ),
    );
    await tester.pumpAndSettle();
  }

  void clienteEnUnaClinica({
    List<String> roles = const ['cliente'],
    List<String> funciones = const ['portal_cliente'],
  }) => e.repositorio
    ..lista = [clinica(1, roles: roles)]
    ..alAbrir[1] = sesionDe(1, roles: roles, funciones: funciones);

  Finder enPerfil(Finder buscado) =>
      find.descendant(of: find.byType(PerfilDeCliente), matching: buscado);

  testWidgets('muestra la clínica, los roles y las funciones del plan', (
    tester,
  ) async {
    clienteEnUnaClinica(
      roles: const ['cliente', 'veterinario'],
      funciones: const ['portal_cliente', 'recordatorios'],
    );
    await abrir(tester);
    // Con los dos roles empieza en la vista profesional: pasa a la de cliente.
    await tocarMenu(tester, 'Cambiar de vista');
    await irAPerfil(tester);

    expect(enPerfil(find.text('Clínica 1')), findsOneWidget);
    expect(find.text('Cliente'), findsOneWidget);
    expect(find.text('Veterinario'), findsOneWidget);
    expect(find.text('Portal del cliente'), findsOneWidget);
    expect(find.text('Recordatorios'), findsOneWidget);
    expect(find.text('Cambiar de vista'), findsOneWidget);
    expect(find.text('Cambiar de clínica'), findsNothing);
  });

  testWidgets('cambiar de clínica vuelve al selector sin pedir credenciales', (
    tester,
  ) async {
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
        clinica(2, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    await abrir(tester);
    await tester.tap(find.text('Clínica 1'));
    await tester.pumpAndSettle();
    await irAPerfil(tester);

    await tester.tap(find.text('Cambiar de clínica'));
    await tester.pumpAndSettle();

    expect(find.text('Elige tu clínica'), findsOneWidget);
    expect(e.auth.inicios, 1);
  });

  testWidgets('cambiar de vista desde el perfil vuelve a la profesional', (
    tester,
  ) async {
    clienteEnUnaClinica(roles: const ['cliente', 'veterinario']);
    await abrir(tester);
    await tocarMenu(tester, 'Cambiar de vista');
    await irAPerfil(tester);

    await tester.tap(find.text('Cambiar de vista'));
    await tester.pumpAndSettle();

    expect(find.byType(MarcoDeVeterinario), findsOneWidget);
    expect(find.text('Próximas citas'), findsNothing);
  });

  testWidgets('cerrar sesión pide confirmación y sale', (tester) async {
    clienteEnUnaClinica();
    await abrir(tester);
    await irAPerfil(tester);

    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('¿Quieres salir de tu cuenta?'), findsOneWidget);

    await tester.tap(find.text('Salir'));
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(e.auth.cierres, 1);
    expect(e.almacen.guardado, isNull);
    expect(e.ultima.id, isNull);
  });

  testWidgets('cancelar no cierra la sesión', (tester) async {
    clienteEnUnaClinica();
    await abrir(tester);
    await irAPerfil(tester);

    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.byType(PerfilDeCliente), findsOneWidget);
    expect(e.auth.cierres, 0);
  });
}
