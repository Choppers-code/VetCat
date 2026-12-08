import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/expediente/compartidor_de_pdf.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart' show CompartidorFalso;
import 'apoyo_portal.dart';

CitaPortalResponse cita(
  int id,
  DateTime inicio, {
  EstadoDeCita estado = EstadoDeCita.confirmada,
  String? tipo = 'CONSULTORIO',
  String? motivo,
}) => CitaPortalResponse(
  id: id,
  mascotaId: 9,
  mascotaNombre: 'Luna',
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: estado,
  tipo: tipo,
  motivo: motivo,
);

void main() {
  late Entorno e;
  late PortalFalso portal;
  late CompartidorFalso compartidor;

  setUp(() {
    portal = PortalFalso();
    compartidor = CompartidorFalso();
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra
      ..add(repositorioDelPortalProvider.overrideWithValue(portal))
      ..add(compartidorDePdfProvider.overrideWithValue(compartidor));
  });

  Future<void> irACitas(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Citas'),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('mis citas (POR-002)', () {
    testWidgets('abre en «Próximas» y muestra hora de la clínica y estado', (
      tester,
    ) async {
      portal.citasDe = [
        cita(
          1,
          DateTime.utc(2026, 12, 4, 9, 30),
          estado: EstadoDeCita.pendiente,
          motivo: 'Vacuna anual',
        ),
      ];
      await irACitas(tester);

      expect(portal.pedidas, [true]);
      expect(find.text('vie 4 dic · 09:30'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Vacuna anual'), findsOneWidget);
      expect(find.text('Pendiente de confirmar'), findsOneWidget);
      expect(find.text('Próximamente'), findsNothing);
    });

    testWidgets('«Historial» pide todas las citas y la cancelada lo dice', (
      tester,
    ) async {
      portal.citasDe = [
        cita(
          2,
          DateTime.utc(2026, 11, 20, 16),
          estado: EstadoDeCita.cancelada,
          tipo: 'DOMICILIO',
        ),
      ];
      await irACitas(tester);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();

      expect(portal.pedidas, [true, false]);
      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('A domicilio'), findsOneWidget);
    });

    testWidgets('sin citas dice que no hay, según la pestaña', (tester) async {
      await irACitas(tester);
      expect(find.text('No tienes citas próximas.'), findsOneWidget);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes citas.'), findsOneWidget);
    });

    testWidgets('un 422 muestra el mensaje del plan; un 500, texto fijo', (
      tester,
    ) async {
      portal.error = errorDeApi(422, 'Tu clínica no incluye el portal.');
      await irACitas(tester);
      expect(find.text('Tu clínica no incluye el portal.'), findsOneWidget);

      portal.error = errorDeApi(500, 'NullPointerException en PortalService');
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    group('pedir cancelación (AGE-008)', () {
      testWidgets('manda el motivo y avisa que la clínica la confirmará', (
        tester,
      ) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        await irACitas(tester);

        await tester.tap(find.text('Pedir cancelación'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Surgió un viaje');
        await tester.pump();
        await tester.tap(find.text('Enviar solicitud'));
        await tester.pumpAndSettle();

        expect(portal.cancelaciones, [(7, 'Surgió un viaje')]);
        expect(
          find.text('Solicitud enviada. La clínica la confirmará.'),
          findsOneWidget,
        );
        // La cita no cambia: la decide el veterinario.
        expect(find.text('Confirmada'), findsOneWidget);
      });

      testWidgets('sin motivo no se puede enviar', (tester) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        await irACitas(tester);

        await tester.tap(find.text('Pedir cancelación'));
        await tester.pumpAndSettle();
        final boton = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Enviar solicitud'),
        );
        expect(boton.onPressed, isNull);
      });

      testWidgets('«Volver» no manda nada', (tester) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        await irACitas(tester);

        await tester.tap(find.text('Pedir cancelación'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Volver'));
        await tester.pumpAndSettle();

        expect(portal.cancelaciones, isEmpty);
      });

      testWidgets('el 422 de las 5 horas se muestra tal cual', (tester) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        portal.errorAlCancelar = errorDeApi(
          422,
          'Solo se puede solicitar la cancelación con al menos 5 horas de '
          'anticipación',
        );
        await irACitas(tester);

        await tester.tap(find.text('Pedir cancelación'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Ya no puedo');
        await tester.pump();
        await tester.tap(find.text('Enviar solicitud'));
        await tester.pumpAndSettle();

        expect(find.textContaining('al menos 5 horas'), findsOneWidget);
        expect(portal.cancelaciones, isEmpty);
      });

      testWidgets('las citas atendidas o canceladas no ofrecen cancelar', (
        tester,
      ) async {
        portal.citasDe = [
          cita(1, DateTime.utc(2026, 11, 1, 16), estado: EstadoDeCita.atendida),
          cita(
            2,
            DateTime.utc(2026, 11, 2, 16),
            estado: EstadoDeCita.cancelada,
          ),
        ];
        await irACitas(tester);
        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();

        expect(find.text('Pedir cancelación'), findsNothing);
      });
    });

    group('comprobante (AGE-015)', () {
      testWidgets('descarga el PDF de la cita y lo comparte', (tester) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        await irACitas(tester);

        await tester.tap(find.text('Comprobante'));
        await tester.pumpAndSettle();

        expect(portal.comprobantesPedidos, [7]);
        final compartido = compartidor.compartidos.single;
        expect(compartido.nombre, 'cita-7.pdf');
        expect(compartido.bytes, [37, 80, 68, 70, 7]);
      });

      testWidgets('una cita cancelada también tiene comprobante', (
        tester,
      ) async {
        portal.citasDe = [
          cita(
            2,
            DateTime.utc(2026, 11, 2, 16),
            estado: EstadoDeCita.cancelada,
          ),
        ];
        await irACitas(tester);
        await tester.tap(find.text('Historial'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Comprobante'));
        await tester.pumpAndSettle();

        expect(portal.comprobantesPedidos, [2]);
      });

      testWidgets('si falla no enseña el texto del backend', (tester) async {
        portal.citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))];
        portal.errorDelComprobante = errorDeApi(500, 'NullPointerException');
        await irACitas(tester);

        await tester.tap(find.text('Comprobante'));
        await tester.pumpAndSettle();

        expect(find.textContaining('NullPointer'), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(compartidor.compartidos, isEmpty);
      });

      testWidgets('mientras descarga no se puede pedir otra vez', (
        tester,
      ) async {
        portal
          ..citasDe = [cita(7, DateTime.utc(2026, 12, 20, 16))]
          ..esperaDelComprobante = Completer<void>();
        await irACitas(tester);

        await tester.tap(find.text('Comprobante'));
        await tester.pump();
        await tester.tap(find.text('Comprobante'));
        await tester.pump();
        portal.esperaDelComprobante!.complete();
        await tester.pumpAndSettle();

        expect(portal.comprobantesPedidos, [7]);
        expect(compartidor.compartidos, hasLength(1));
      });
    });
  });
}
