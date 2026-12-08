import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_personal.dart';
import 'package:vetcat_admin/features/clinica/personal.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Finder enElMenu(String texto) => find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text(texto),
  );

  Future<void> abrirPersonal(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    await e.abrir(tester);
    await tester.tap(enElMenu('Personal'));
    await tester.pumpAndSettle();
  }

  /// Botón de la fila de [nombre].
  Finder boton(String nombre, String texto) => find.descendant(
    of: find.ancestor(of: find.text(nombre), matching: find.byType(Card)),
    matching: find.widgetWithText(TextButton, texto),
  );

  group('lista', () {
    testWidgets('muestra nombre, roles y estado; activos primero', (
      tester,
    ) async {
      e.personal.lista = [
        miembro('b', nombre: 'Beto Ruiz', activo: false),
        miembro(
          'a',
          nombre: 'Ana Torres',
          roles: ['clinica_admin', 'veterinario'],
        ),
        miembro('c', roles: ['recepcionista']),
      ];

      await abrirPersonal(tester);

      expect(find.text('Personal'), findsWidgets);
      expect(find.text('Administrador'), findsOneWidget);
      expect(find.text('Veterinario'), findsNWidgets(2));
      expect(find.text('Recepción'), findsOneWidget);
      expect(find.text('Sin nombre'), findsOneWidget);
      expect(find.text('Inactivo'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Ana Torres')).dy,
        lessThan(tester.getTopLeft(find.text('Beto Ruiz')).dy),
      );
      expect(boton('Beto Ruiz', 'Reactivar'), findsOneWidget);
      expect(boton('Ana Torres', 'Desactivar'), findsOneWidget);
    });

    testWidgets('sin personal lo dice', (tester) async {
      e.personal.lista = [];

      await abrirPersonal(tester);

      expect(find.text('Aún no hay personal en la clínica.'), findsOneWidget);
    });

    testWidgets('si falla no enseña el texto del backend y deja reintentar', (
      tester,
    ) async {
      e.personal.errorAlListar = errorDeApi(500, 'SQL: relación inexistente');

      await abrirPersonal(tester);

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      e.personal.errorAlListar = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Ana Torres'), findsOneWidget);
    });

    testWidgets('el menú solo la ofrece al administrador de la clínica', (
      tester,
    ) async {
      e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'veterinario'});
      e.sesiones.lista = [
        clinica(1, roles: ['veterinario']),
      ];
      e.sesiones.alAbrir[1] = sesionDe(1, roles: ['veterinario']);

      await e.abrir(tester);

      expect(enElMenu('Personal'), findsNothing);
      expect(e.personal.listados, 0);
    });
  });

  group('editar', () {
    setUp(() {
      e.personal.lista = [
        miembro('a', nombre: 'Ana Torres', roles: ['clinica_admin']),
        miembro('v', nombre: 'Vale Díaz'),
      ];
    });

    Future<void> abrirEdicion(WidgetTester tester) async {
      await abrirPersonal(tester);
      await tester.tap(boton('Vale Díaz', 'Editar'));
      await tester.pumpAndSettle();
    }

    Finder casilla(String rol) => find.widgetWithText(CheckboxListTile, rol);

    testWidgets('guarda roles y nombre y refresca la lista', (tester) async {
      await abrirEdicion(tester);

      await tester.tap(casilla('Recepción'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        ' Valeria Díaz ',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      final (id, datos) = e.personal.cambios.single;
      expect(id, 'v');
      expect(datos.aJson(), {
        'roles': ['veterinario', 'recepcionista'],
        'nombre': 'Valeria Díaz',
      });
      expect(find.text('Cambios guardados'), findsOneWidget);
      expect(find.text('Valeria Díaz'), findsOneWidget);
      expect(find.text('Recepción'), findsOneWidget);
    });

    testWidgets('sin ningún rol no deja guardar', (tester) async {
      await abrirEdicion(tester);

      await tester.tap(casilla('Veterinario'));
      await tester.pumpAndSettle();

      expect(find.text('Elige al menos un rol.'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Guardar'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('un nombre vacío no se manda', (tester) async {
      await abrirEdicion(tester);

      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), '  ');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(e.personal.cambios.single.$2.aJson(), {
        'roles': ['veterinario'],
      });
    });

    testWidgets('un 409 muestra el motivo del backend', (tester) async {
      e.personal.error = errorDeApi(
        409,
        'La clínica debe conservar al menos un administrador activo',
      );
      await abrirEdicion(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('La clínica debe conservar al menos un administrador activo'),
        findsOneWidget,
      );
    });

    testWidgets('un 403 lleva texto fijo, no el del backend', (tester) async {
      e.personal.error = errorDeApi(403, 'Access Denied: rol veterinario');
      await abrirEdicion(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Access Denied'), findsNothing);
      expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    });
  });

  group('desactivar y reactivar', () {
    setUp(() {
      e.personal.lista = [
        miembro('a', nombre: 'Ana Torres', roles: ['clinica_admin']),
        miembro('v', nombre: 'Vale Díaz'),
        miembro('b', nombre: 'Beto Ruiz', activo: false),
      ];
    });

    testWidgets('desactivar pide confirmación y deja a la persona inactiva', (
      tester,
    ) async {
      await abrirPersonal(tester);

      await tester.tap(boton('Vale Díaz', 'Desactivar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Desactivar a esta persona?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Desactivar'),
        ),
      );
      await tester.pumpAndSettle();

      expect(e.personal.desactivados, ['v']);
      expect(find.text('Persona desactivada'), findsOneWidget);
      expect(boton('Vale Díaz', 'Reactivar'), findsOneWidget);
    });

    testWidgets('cancelar no desactiva', (tester) async {
      await abrirPersonal(tester);

      await tester.tap(boton('Vale Díaz', 'Desactivar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(e.personal.desactivados, isEmpty);
    });

    testWidgets('reactivar vuelve a dejarla activa', (tester) async {
      await abrirPersonal(tester);

      await tester.tap(boton('Beto Ruiz', 'Reactivar'));
      await tester.pumpAndSettle();

      expect(e.personal.reactivados, ['b']);
      expect(find.text('Persona reactivada'), findsOneWidget);
      expect(find.text('Inactivo'), findsNothing);
    });

    testWidgets('el límite del plan se explica con el texto del backend', (
      tester,
    ) async {
      e.personal.error = errorDeApi(
        422,
        'El plan de la clínica no permite más usuarios',
      );
      await abrirPersonal(tester);

      await tester.tap(boton('Beto Ruiz', 'Reactivar'));
      await tester.pumpAndSettle();

      expect(
        find.text('El plan de la clínica no permite más usuarios'),
        findsOneWidget,
      );
      expect(boton('Beto Ruiz', 'Reactivar'), findsOneWidget);
    });
  });

  group('alta', () {
    setUp(() {
      e.personal.lista = [
        miembro('a', nombre: 'Ana Torres', roles: ['clinica_admin']),
      ];
    });

    Future<void> abrirAlta(WidgetTester tester) async {
      await abrirPersonal(tester);
      await tester.tap(find.text('Nueva persona'));
      await tester.pumpAndSettle();
    }

    Finder campo(String etiqueta) =>
        find.widgetWithText(TextFormField, etiqueta);
    Finder casilla(String rol) => find.widgetWithText(CheckboxListTile, rol);

    Future<void> elegirRol(WidgetTester tester, String rol) async {
      await tester.ensureVisible(casilla(rol));
      await tester.tap(casilla(rol));
      await tester.pumpAndSettle();
    }

    Future<void> llenarValido(WidgetTester tester) async {
      await tester.enterText(campo('Correo'), 'nueva@vetcat.mx');
      await tester.enterText(campo('Nombre'), 'Nora Vega');
      await elegirRol(tester, 'Veterinario');
    }

    testWidgets('da de alta con roles múltiples y refresca la lista', (
      tester,
    ) async {
      await abrirAlta(tester);
      final listadosAntes = e.personal.listados;

      await tester.enterText(campo('Correo'), ' nueva@vetcat.mx ');
      await tester.enterText(campo('Nombre'), ' Nora Vega ');
      await elegirRol(tester, 'Veterinario');
      await elegirRol(tester, 'Recepción');
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();

      expect(e.personal.altas.single.aJson(), {
        'correo': 'nueva@vetcat.mx',
        'nombre': 'Nora Vega',
        'roles': ['veterinario', 'recepcionista'],
      });
      expect(e.personal.listados, greaterThan(listadosAntes));
      expect(find.text('Nora Vega'), findsOneWidget);
      expect(find.text('Persona agregada al personal.'), findsOneWidget);
    });

    testWidgets('un correo inválido no llama al backend', (tester) async {
      await abrirAlta(tester);

      await tester.enterText(campo('Correo'), 'sin-arroba');
      await tester.enterText(campo('Nombre'), 'Nora Vega');
      await elegirRol(tester, 'Veterinario');
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();

      expect(find.text('Correo no válido'), findsOneWidget);
      expect(e.personal.altas, isEmpty);
    });

    testWidgets('sin nombre no llama al backend', (tester) async {
      await abrirAlta(tester);

      await tester.enterText(campo('Correo'), 'nueva@vetcat.mx');
      await elegirRol(tester, 'Veterinario');
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe el nombre'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(e.personal.altas, isEmpty);
    });

    testWidgets('sin ningún rol no deja enviar', (tester) async {
      await abrirAlta(tester);

      await tester.enterText(campo('Correo'), 'nueva@vetcat.mx');
      await tester.enterText(campo('Nombre'), 'Nora Vega');

      expect(find.text('Elige al menos un rol.'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Dar de alta'))
            .onPressed,
        isNull,
      );
      expect(e.personal.altas, isEmpty);
    });

    for (final (estado, mensaje) in [
      (409, 'La clínica se quedaría sin administrador activo'),
      (422, 'El plan de la clínica no permite más usuarios'),
    ]) {
      testWidgets('un $estado muestra el mensaje del backend', (tester) async {
        e.personal.error = errorDeApi(estado, mensaje);
        await abrirAlta(tester);

        await llenarValido(tester);
        await tester.tap(find.text('Dar de alta'));
        await tester.pumpAndSettle();

        expect(find.text(mensaje), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('nueva@vetcat.mx'), findsOneWidget);
        expect(find.text('Nora Vega'), findsOneWidget);
        expect(
          tester.widget<CheckboxListTile>(casilla('Veterinario')).value,
          isTrue,
        );
        expect(e.personal.altas, isEmpty);
      });
    }

    testWidgets('un 503 avisa que cuentas o correo no están disponibles', (
      tester,
    ) async {
      e.personal.error = errorDeApi(
        503,
        'KeycloakConnectionException: no se pudo crear el usuario',
      );
      await abrirAlta(tester);

      await llenarValido(tester);
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();

      expect(find.textContaining('KeycloakConnectionException'), findsNothing);
      expect(find.textContaining('no está disponible'), findsOneWidget);
      expect(e.personal.altas, isEmpty);
    });

    testWidgets('si el diálogo se desmonta con el alta en vuelo, refresca y '
        'avisa', (tester) async {
      final espera = Completer<void>();
      e.personal.esperaAlAgregar = espera.future;
      await abrirAlta(tester);
      await llenarValido(tester);
      final listadosAntes = e.personal.listados;

      await tester.tap(find.text('Dar de alta'));
      await tester.pump();

      // Como tocar fuera: el diálogo se cierra mientras el POST sigue.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      espera.complete();
      await tester.pumpAndSettle();

      expect(e.personal.listados, greaterThan(listadosAntes));
      expect(find.text('Persona agregada al personal.'), findsOneWidget);
    });
  });

  testWidgets('el administrador de la clínica ve el botón de alta', (
    tester,
  ) async {
    await _abrirPantallaConRoles(tester, e, ['clinica_admin']);

    expect(find.text('Nueva persona'), findsOneWidget);
  });

  testWidgets('otro rol de la clínica no ve el botón de alta', (tester) async {
    await _abrirPantallaConRoles(tester, e, ['veterinario']);

    expect(find.text('Nueva persona'), findsNothing);
  });

  testWidgets('el botón del título cabe a 280 px de ancho', (tester) async {
    tester.view.physicalSize = const Size(280, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    e.personal.lista = [];

    await _abrirPantallaConRoles(tester, e, ['clinica_admin']);

    expect(find.text('Nueva persona'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('el modelo lee el contrato y el cuerpo omite un nombre vacío', () {
    final m = MiembroDelPersonal.desdeJson({
      'keycloakId': '7b0c',
      'roles': ['veterinario', 'clinica_admin'],
      'estado': 'INACTIVO',
      'nombre': null,
    });

    expect(m.keycloakId, '7b0c');
    expect(m.roles, ['veterinario', 'clinica_admin']);
    expect(m.activo, isFalse);
    expect(m.nombre, isNull);
    expect(const RolesRequest(roles: ['veterinario']).aJson(), {
      'roles': ['veterinario'],
    });
    expect(
      const PersonalRequest(
        correo: ' nora@vetcat.mx ',
        nombre: ' Nora Vega ',
        roles: ['veterinario', 'recepcionista'],
      ).aJson(),
      {
        'correo': 'nora@vetcat.mx',
        'nombre': 'Nora Vega',
        'roles': ['veterinario', 'recepcionista'],
      },
    );
  });
}

/// Abre la pantalla de personal directamente, sin el router, para probar qué
/// ofrece según el rol de la clínica.
Future<void> _abrirPantallaConRoles(
  WidgetTester tester,
  Entorno entorno,
  List<String> roles,
) async {
  final estado = ConSesion(
    identidad: SesionFalsa(rolesDePrueba: {'otro'}),
    clinicas: [clinica(1, roles: roles)],
    clinica: sesionDe(1, roles: roles),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...entorno.overrides,
        sesionProvider.overrideWith(() => _SesionFija(estado)),
      ],
      child: MaterialApp(
        theme: VetcatTema.claro,
        home: const Scaffold(body: PantallaDePersonal()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _SesionFija extends ControladorDeSesion {
  _SesionFija(this.estado);

  final EstadoDeSesion estado;

  @override
  EstadoDeSesion build() => estado;
}
