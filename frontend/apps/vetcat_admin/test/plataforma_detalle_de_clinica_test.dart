import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirDetalle(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa();
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Clínicas (plataforma)'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver detalle'));
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.tap(find.text(texto).last);
    await tester.pumpAndSettle();
  }

  group('detalle (CLI-008)', () {
    testWidgets('muestra contacto, plan y uso frente a los límites', (
      tester,
    ) async {
      await abrirDetalle(tester);

      expect(find.text('Clínica Uno'), findsOneWidget);
      expect(find.text('Correo de contacto: hola@uno.mx'), findsOneWidget);
      expect(find.text('Teléfono de contacto: 5551234'), findsOneWidget);
      expect(find.text('Zona horaria: America/Mexico_City'), findsOneWidget);
      expect(find.text('Última actividad: sin actividad'), findsOneWidget);
      expect(find.text('Vigente hasta: 31/12/2026'), findsOneWidget);
      expect(find.text('Usuarios'), findsOneWidget);
      expect(find.text('3 / 5'), findsOneWidget);
      expect(find.text('8 (sin límite)'), findsOneWidget);
    });

    testWidgets('si falla la lectura ofrece reintentar', (tester) async {
      e.plataforma.errorAlDetalle = errorDeApi(500, 'boom');

      await abrirDetalle(tester);

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('boom'), findsNothing);
    });

    testWidgets('el menú marca Clínicas (plataforma)', (tester) async {
      await abrirDetalle(tester);

      final menu = tester.widget<NavigationRail>(find.byType(NavigationRail));
      final marcado = menu.destinations[menu.selectedIndex!].label as Text;
      expect(marcado.data, 'Clínicas (plataforma)');
    });

    testWidgets('vuelve a la lista', (tester) async {
      await abrirDetalle(tester);

      await tocar(tester, 'Clínicas de la plataforma');

      expect(find.text('Ver detalle'), findsOneWidget);
    });
  });

  group('editar (CLI-003)', () {
    testWidgets('guarda nombre, contacto y zona', (tester) async {
      await abrirDetalle(tester);
      await tocar(tester, 'Editar datos');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre de la clínica'),
        ' Clínica Centro ',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo de contacto (opcional)'),
        '',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Zona horaria'),
        'America/Bogota',
      );
      await tocar(tester, 'Guardar');

      final (id, datos) = e.plataforma.ediciones.single;
      expect(id, 1);
      expect(datos.aJson(), {
        'nombre': 'Clínica Centro',
        'telefonoContacto': '5551234',
        'zonaHoraria': 'America/Bogota',
      });
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Datos de Clínica Centro guardados.'), findsOneWidget);
      expect(find.text('Zona horaria: America/Bogota'), findsOneWidget);
    });

    testWidgets('un 422 se muestra sin perder lo escrito', (tester) async {
      e.plataforma.errorAlGuardar = errorDeApi(
        422,
        'La zona horaria no es válida',
      );
      await abrirDetalle(tester);
      await tocar(tester, 'Editar datos');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Zona horaria'),
        'Marte/Olimpo',
      );

      await tocar(tester, 'Guardar');

      expect(find.text('La zona horaria no es válida'), findsOneWidget);
      expect(find.text('Marte/Olimpo'), findsOneWidget);
    });

    testWidgets('sin nombre no llama al backend', (tester) async {
      await abrirDetalle(tester);
      await tocar(tester, 'Editar datos');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre de la clínica'),
        '  ',
      );

      await tocar(tester, 'Guardar');

      expect(find.text('Obligatorio'), findsOneWidget);
      expect(e.plataforma.ediciones, isEmpty);
    });
  });

  group('suspender y reactivar (CLI-004, CLI-005)', () {
    testWidgets('suspende tras confirmar y ofrece reactivar', (tester) async {
      await abrirDetalle(tester);

      await tocar(tester, 'Suspender');
      expect(find.textContaining('no podrán entrar'), findsOneWidget);
      await tocar(tester, 'Suspender');

      expect(e.plataforma.cambiosDeEstado, [(1, 'suspender')]);
      expect(find.text('SUSPENDIDA'), findsOneWidget);
      expect(find.text('Clínica Uno suspendida.'), findsOneWidget);
      expect(find.text('Reactivar'), findsOneWidget);
    });

    testWidgets('cancelar no suspende', (tester) async {
      await abrirDetalle(tester);

      await tocar(tester, 'Suspender');
      await tocar(tester, 'Cancelar');

      expect(e.plataforma.cambiosDeEstado, isEmpty);
      expect(find.text('ACTIVA'), findsOneWidget);
    });

    testWidgets('reactiva una suspendida', (tester) async {
      e.plataforma.detalles[1] = clinicaDetalle(
        1,
        'Clínica Uno',
        estado: 'SUSPENDIDA',
      );
      await abrirDetalle(tester);

      await tocar(tester, 'Reactivar');
      await tocar(tester, 'Reactivar');

      expect(e.plataforma.cambiosDeEstado, [(1, 'reactivar')]);
      expect(find.text('ACTIVA'), findsOneWidget);
      expect(find.text('Clínica Uno reactivada.'), findsOneWidget);
    });

    testWidgets('un 409 se avisa y la clínica no cambia', (tester) async {
      e.plataforma.errorAlGuardar = errorDeApi(
        409,
        'La clínica ya está suspendida',
      );
      await abrirDetalle(tester);

      await tocar(tester, 'Suspender');
      await tocar(tester, 'Suspender');

      expect(find.text('La clínica ya está suspendida'), findsOneWidget);
      expect(find.text('ACTIVA'), findsOneWidget);
    });
  });

  group('baja (CLI-006)', () {
    testWidgets('solo se confirma escribiendo el nombre exacto', (
      tester,
    ) async {
      await abrirDetalle(tester);
      await tocar(tester, 'Dar de baja');

      FilledButton confirmar() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Dar de baja'),
      );
      expect(confirmar().onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'Clínica');
      await tester.pump();
      expect(confirmar().onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, 'Clínica Uno');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Dar de baja'));
      await tester.pumpAndSettle();

      expect(e.plataforma.cambiosDeEstado, [(1, 'baja:Clínica Uno')]);
      expect(find.text('BAJA'), findsOneWidget);
      expect(find.textContaining('está dada de baja'), findsOneWidget);
      expect(find.text('Editar datos'), findsNothing);
      expect(find.text('Reactivar'), findsNothing);
    });

    testWidgets('una clínica de baja no ofrece acciones', (tester) async {
      e.plataforma.detalles[1] = clinicaDetalle(
        1,
        'Clínica Uno',
        estado: 'BAJA',
      );

      await abrirDetalle(tester);

      expect(find.text('Editar datos'), findsNothing);
      expect(find.text('Suspender'), findsNothing);
      expect(find.text('Dar de baja'), findsNothing);
    });
  });
}
