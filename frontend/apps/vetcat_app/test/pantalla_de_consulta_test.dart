import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/expediente/pantalla_de_consulta.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';

ConsultaResponse consultaCon({
  EstadoDeConsulta estado = EstadoDeConsulta.abierta,
  ConsultaVersionResponse? version,
}) => ConsultaResponse(
  id: 5,
  mascotaId: 9,
  estado: estado,
  abiertaEn: DateTime.utc(2026, 12, 3, 16, 30),
  version:
      version ??
      const ConsultaVersionResponse(
        numero: 2,
        motivo: 'Vómito',
        pesoKg: 4.5,
        diagnosticos: ['Gastritis'],
        medicamentos: [
          MedicamentoResponse(
            nombre: 'Omeprazol',
            dosis: '5 mg',
            frecuencia: 'cada 12 h',
            duracion: '7 días',
          ),
        ],
      ),
);

void main() {
  late ExpedienteFalso expediente;
  setUp(() => expediente = ExpedienteFalso()..contenido = consultaCon());

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeExpedienteProvider.overrideWithValue(expediente),
          rolesProvider.overrideWithValue(roles),
          clinicaIdProvider.overrideWithValue(1),
        ],
        child: const MaterialApp(home: PantallaDeConsulta(consultaId: 5)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> escribir(WidgetTester tester, String etiqueta, String texto) =>
      tester.enterText(campo(etiqueta), texto);

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.text('Guardar versión'));
    await tester.pumpAndSettle();
  }

  group('contenido', () {
    testWidgets('muestra la última versión de la consulta', (tester) async {
      await abrir(tester);

      expect(find.textContaining('Abierta'), findsOneWidget);
      expect(find.textContaining('versión 2'), findsOneWidget);
      expect(find.text('Vómito'), findsOneWidget);
      expect(find.text('4.5'), findsOneWidget);
      expect(find.text('Gastritis'), findsOneWidget);
      expect(find.text('Omeprazol'), findsOneWidget);
      expect(find.text('5 mg · cada 12 h · 7 días'), findsOneWidget);
    });

    testWidgets('un error de lectura no muestra detalle y deja reintentar', (
      tester,
    ) async {
      expediente.errorAlLeerConsulta = errorDeApi(403, 'Detalle interno');
      await abrir(tester);

      expect(find.textContaining('Detalle interno'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('el administrador solo lee: sin botones ni edición', (
      tester,
    ) async {
      await abrir(tester, roles: const ['clinica_admin']);

      expect(find.textContaining('Solo lectura'), findsOneWidget);
      expect(find.text('Guardar versión'), findsNothing);
      expect(find.text('Cerrar consulta'), findsNothing);
      expect(
        tester.widget<TextFormField>(campo('Motivo')).enabled,
        isTrue,
        reason: 'es de solo lectura, no deshabilitado',
      );
      await tester.enterText(campo('Motivo'), 'Otro');
      expect(find.text('Otro'), findsNothing);
      expect(expediente.guardadas, isEmpty);
    });
  });

  group('guardar versiones (EXP-002, EXP-006)', () {
    testWidgets('manda lo escrito con la última versión como base', (
      tester,
    ) async {
      await abrir(tester);
      await escribir(tester, 'Motivo', 'Vómito desde ayer');
      await escribir(tester, 'Temperatura (°C)', '38,5');
      await tester.enterText(
        find.widgetWithText(TextField, 'Añadir a tratamientos'),
        'Dieta blanda',
      );
      await tester.tap(find.byTooltip('Añadir a tratamientos'));
      await tester.pump();
      await guardar(tester);

      final c = expediente.guardadas.single;
      expect(c.versionBase, 2);
      expect(c.motivo, 'Vómito desde ayer');
      expect(c.pesoKg, 4.5);
      expect(c.temperaturaC, 38.5);
      expect(c.diagnosticos, ['Gastritis']);
      expect(c.tratamientos, ['Dieta blanda']);
      expect(c.medicamentos.single.nombre, 'Omeprazol');
      expect(find.text('Versión 3 guardada'), findsOneWidget);
    });

    testWidgets('el siguiente guardado parte de la versión recién creada', (
      tester,
    ) async {
      await abrir(tester);
      await guardar(tester);
      await guardar(tester);

      expect(expediente.guardadas.map((c) => c.versionBase), [2, 3]);
    });

    testWidgets('un conflicto avisa sin perder lo escrito', (tester) async {
      expediente.errorAlGuardar = errorDeApi(
        409,
        'Otra persona guardó antes que tú.',
      );
      await abrir(tester);
      await escribir(tester, 'Motivo', 'Lo que escribí');
      await guardar(tester);

      expect(find.text('Otra persona guardó antes que tú.'), findsOneWidget);
      expect(find.text('Lo que escribí'), findsOneWidget);
      expect(
        find.text('Cargar la última versión (descarta lo escrito)'),
        findsOneWidget,
      );
    });

    testWidgets('cargar la última versión vuelve a leer la consulta', (
      tester,
    ) async {
      expediente.errorAlGuardar = errorDeApi(409, 'Otra persona guardó.');
      await abrir(tester);
      await escribir(tester, 'Motivo', 'Lo que escribí');
      await guardar(tester);

      expediente.contenido = consultaCon(
        version: const ConsultaVersionResponse(numero: 3, motivo: 'De otra'),
      );
      await tester.tap(
        find.text('Cargar la última versión (descarta lo escrito)'),
      );
      await tester.pumpAndSettle();

      expect(find.text('De otra'), findsOneWidget);
      expect(find.textContaining('versión 3'), findsOneWidget);
      expect(find.text('Lo que escribí'), findsNothing);
    });

    testWidgets('un peso que no es número positivo no se envía', (
      tester,
    ) async {
      await abrir(tester);
      await escribir(tester, 'Peso (kg)', '0');
      await guardar(tester);

      expect(find.text('Debe ser un número mayor que 0'), findsOneWidget);
      expect(expediente.guardadas, isEmpty);
    });
  });

  group('cerrar (EXP-005)', () {
    Future<void> cerrar(WidgetTester tester) async {
      await tester.tap(find.text('Cerrar consulta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar consulta').last);
      await tester.pumpAndSettle();
    }

    testWidgets('sin cambios cierra sin crear una versión repetida', (
      tester,
    ) async {
      await abrir(tester);
      await cerrar(tester);

      expect(expediente.guardadas, isEmpty);
      expect(expediente.cerradas, [5]);
      expect(find.text('Consulta cerrada'), findsOneWidget);
    });

    testWidgets('tras guardar, cerrar sin más cambios no vuelve a guardar', (
      tester,
    ) async {
      await abrir(tester);
      await escribir(tester, 'Motivo', 'Vómito leve');
      await guardar(tester);
      await cerrar(tester);

      expect(expediente.guardadas, hasLength(1));
      expect(expediente.cerradas, [5]);
    });

    testWidgets('guarda lo escrito, cierra y deja de ofrecer cerrar', (
      tester,
    ) async {
      await abrir(tester);
      await escribir(tester, 'Motivo', 'Vómito leve');
      await tester.tap(find.text('Cerrar consulta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar consulta').last);
      await tester.pumpAndSettle();

      expect(expediente.guardadas.single.motivo, 'Vómito leve');
      expect(expediente.cerradas, [5]);
      expect(find.text('Consulta cerrada'), findsOneWidget);
      expect(find.textContaining('Cerrada'), findsOneWidget);
      expect(find.text('Cerrar consulta'), findsNothing);
    });

    testWidgets('salir de la pantalla mientras guarda no cierra después', (
      tester,
    ) async {
      final espera = Completer<void>();
      expediente.esperaAlGuardar = espera;
      tester.view.physicalSize = const Size(800, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositorioDeExpedienteProvider.overrideWithValue(expediente),
            rolesProvider.overrideWithValue(const ['veterinario']),
            clinicaIdProvider.overrideWithValue(1),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PantallaDeConsulta(consultaId: 5),
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await escribir(tester, 'Motivo', 'Vómito leve');
      await tester.tap(find.text('Cerrar consulta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar consulta').last);
      await tester.pump();
      expect(expediente.guardadas, hasLength(1));

      await tester.pageBack();
      await tester.pumpAndSettle();
      espera.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(expediente.cerradas, isEmpty);
      expect(find.text('Abrir'), findsOneWidget);
    });

    testWidgets('cancelar el aviso no guarda ni cierra', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Cerrar consulta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(expediente.guardadas, isEmpty);
      expect(expediente.cerradas, isEmpty);
    });

    testWidgets(
      'sin diagnóstico o tratamiento el 422 se muestra y sigue abierta',
      (tester) async {
        expediente.errorAlCerrar = errorDeApi(
          422,
          'Falta el diagnóstico o el tratamiento.',
        );
        await abrir(tester);
        await tester.tap(find.text('Cerrar consulta'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cerrar consulta').last);
        await tester.pumpAndSettle();

        expect(
          find.text('Falta el diagnóstico o el tratamiento.'),
          findsOneWidget,
        );
        expect(find.text('Cerrar consulta'), findsOneWidget);
        expect(find.textContaining('Abierta'), findsOneWidget);
      },
    );

    testWidgets('una cerrada se corrige con una versión nueva', (tester) async {
      expediente.contenido = consultaCon(estado: EstadoDeConsulta.cerrada);
      await abrir(tester);

      expect(find.textContaining('versión de corrección'), findsOneWidget);
      expect(find.text('Cerrar consulta'), findsNothing);
      await escribir(tester, 'Motivo', 'Corregido');
      await guardar(tester);

      expect(expediente.guardadas.single.versionBase, 2);
      expect(expediente.cerradas, isEmpty);
    });
  });
}
