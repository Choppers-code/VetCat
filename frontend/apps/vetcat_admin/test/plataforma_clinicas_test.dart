import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_plataforma.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirClinicas(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa();
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Clínicas (plataforma)'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista clínicas con plan, vigencia y uso', (tester) async {
    await abrirClinicas(tester);

    expect(find.text('Clínica Uno'), findsOneWidget);
    expect(
      find.text('Plan: Básico · Vigente hasta: 31/12/2026'),
      findsOneWidget,
    );
    expect(
      find.text('Personal activo: 3 · Mascotas activas: 8'),
      findsOneWidget,
    );
  });

  testWidgets('asigna un plan a una clínica', (tester) async {
    e.plataforma.catalogoDePlanes = [
      planDePlataforma(1, 'Básico'),
      planDePlataforma(2, 'Premium'),
    ];
    await abrirClinicas(tester);

    await tester.tap(find.text('Asignar plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Premium').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asignar'));
    await tester.pumpAndSettle();

    expect(e.plataforma.planesAsignados.single, (1, 2));
    expect(find.textContaining('Plan Premium asignado'), findsOneWidget);
  });

  testWidgets('registra un pago y muestra la vigencia resultante', (
    tester,
  ) async {
    await abrirClinicas(tester);

    await tester.tap(find.text('Registrar pago'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '150.50');
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();

    final (clinicaId, pago) = e.plataforma.pagos.single;
    expect(clinicaId, 1);
    expect(pago.monto, 150.5);
    expect(find.textContaining('Pago registrado'), findsOneWidget);
  });

  testWidgets('si la lista falla, ofrece reintentar', (tester) async {
    e.plataforma.errorAlListarClinicas = errorDeApi(500, 'boom');

    await abrirClinicas(tester);

    expect(find.text('Reintentar'), findsOneWidget);
  });
  group('alta de clínica (CLI-001, CLI-002, #575)', () {
    Finder campo(String etiqueta) =>
        find.widgetWithText(TextFormField, etiqueta);

    Future<void> abrirAlta(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await abrirClinicas(tester);
      await tester.tap(find.text('Nueva clínica'));
      await tester.pumpAndSettle();
    }

    Future<void> llenarObligatorios(WidgetTester tester) async {
      await tester.enterText(campo('Nombre de la clínica'), '  Clínica Sur ');
      await tester.enterText(campo('Nombre del administrador'), 'Rosa Díaz');
      await tester.enterText(campo('Correo del administrador'), 'rosa@sur.mx');
    }

    Future<void> crear(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Crear'));
      await tester.pumpAndSettle();
    }

    test('el cuerpo omite el contacto vacío', () {
      const alta = AltaClinicaRequest(
        nombre: 'Sur',
        zonaHoraria: 'America/Mexico_City',
        nombreAdministrador: 'Rosa',
        correoAdministrador: 'rosa@sur.mx',
        planId: 2,
        correoContacto: '',
      );
      expect(alta.aJson(), {
        'nombre': 'Sur',
        'zonaHoraria': 'America/Mexico_City',
        'nombreAdministrador': 'Rosa',
        'correoAdministrador': 'rosa@sur.mx',
        'planId': 2,
      });
      expect(
        const AltaClinicaRequest(
          nombre: 'Sur',
          zonaHoraria: 'America/Bogota',
          nombreAdministrador: 'Rosa',
          correoAdministrador: 'rosa@sur.mx',
          planId: 2,
          correoContacto: 'hola@sur.mx',
          telefonoContacto: '5551234',
        ).aJson(),
        containsPair('telefonoContacto', '5551234'),
      );
    });

    testWidgets('crea la clínica con su administrador y refresca la lista', (
      tester,
    ) async {
      e.plataforma.catalogoDePlanes = [
        planDePlataforma(1, 'Básico'),
        planDePlataforma(2, 'Premium'),
      ];
      await abrirAlta(tester);
      await llenarObligatorios(tester);
      await tester.enterText(campo('Teléfono de contacto (opcional)'), '555');
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Premium').last);
      await tester.pumpAndSettle();

      await crear(tester);

      final alta = e.plataforma.altas.single;
      expect(alta.nombre, 'Clínica Sur');
      expect(alta.nombreAdministrador, 'Rosa Díaz');
      expect(alta.correoAdministrador, 'rosa@sur.mx');
      expect(alta.planId, 2);
      expect(alta.zonaHoraria, 'America/Mexico_City');
      expect(alta.telefonoContacto, '555');
      expect(alta.correoContacto, isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Clínica Sur'), findsOneWidget);
      expect(
        find.text(
          'Clínica Sur creada. Rosa Díaz recibirá un correo para fijar '
          'su contraseña.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sin los obligatorios no llama al backend', (tester) async {
      await abrirAlta(tester);

      await crear(tester);

      expect(find.text('Obligatorio'), findsNWidgets(3));
      expect(e.plataforma.altas, isEmpty);
    });

    testWidgets('un correo mal escrito no se manda', (tester) async {
      await abrirAlta(tester);
      await llenarObligatorios(tester);
      await tester.enterText(campo('Correo del administrador'), 'rosa@');
      await tester.enterText(campo('Correo de contacto (opcional)'), 'sur');

      await crear(tester);

      expect(find.text('Correo no válido'), findsNWidgets(2));
      expect(e.plataforma.altas, isEmpty);
    });

    testWidgets('sin planes en el catálogo no deja crear', (tester) async {
      e.plataforma.catalogoDePlanes = [];
      await abrirAlta(tester);
      await llenarObligatorios(tester);

      expect(find.text('Primero crea un plan en el catálogo.'), findsOneWidget);
      await crear(tester);
      expect(e.plataforma.altas, isEmpty);
    });

    testWidgets('un 409 muestra el mensaje y conserva lo escrito', (
      tester,
    ) async {
      e.plataforma.errorAlGuardar = errorDeApi(
        409,
        'Ya existe una clínica con ese nombre',
      );
      await abrirAlta(tester);
      await llenarObligatorios(tester);

      await crear(tester);

      expect(find.text('Ya existe una clínica con ese nombre'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('rosa@sur.mx'), findsOneWidget);
    });

    testWidgets('un 503 muestra texto fijo, no el del backend', (tester) async {
      e.plataforma.errorAlGuardar = errorDeApi(503, 'Keycloak caído');
      await abrirAlta(tester);
      await llenarObligatorios(tester);

      await crear(tester);

      expect(find.text('Keycloak caído'), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('cancelar no crea nada', (tester) async {
      await abrirAlta(tester);
      await llenarObligatorios(tester);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(e.plataforma.altas, isEmpty);
    });
  });
}
