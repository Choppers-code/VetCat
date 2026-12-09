import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/features/agenda/dialogo_de_cancelar.dart';
import 'package:vetcat_admin/features/agenda/dialogo_de_cita.dart';
import 'package:vetcat_admin/features/agenda/dialogo_de_disponibilidad.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'agenda_apoyo.dart';
import 'apoyo.dart';

void main() {
  late Entorno e;
  late AgendaFalsa agenda;
  setUp(() {
    e = Entorno();
    agenda = AgendaFalsa(e);
  });

  final cancelar = find.byType(DialogoDeCancelar);
  final disponibilidad = find.byType(DialogoDeDisponibilidad);
  final botonCancelar = find.widgetWithText(FilledButton, 'Cancelar cita');

  Future<void> abrirCancelar(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Cancelar cita'));
    await tester.pumpAndSettle();
  }

  group('cancelar', () {
    testWidgets('pide motivo, confirma y vuelve a pedir la agenda', (
      tester,
    ) async {
      agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
      await abrirAgenda(tester, e, agenda);
      final consultas = agenda.consultas.length;
      await abrirCancelar(tester);

      expect(find.text('Luna · 08/12/2026 09:00 · Dra. Ana'), findsOneWidget);
      expect(find.textContaining('No se puede deshacer'), findsOneWidget);
      expect(tester.widget<FilledButton>(botonCancelar).enabled, isFalse);

      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo'),
        '  El cliente avisó por teléfono  ',
      );
      await tester.pumpAndSettle();
      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();

      expect(agenda.canceladas, [(5, 'El cliente avisó por teléfono')]);
      expect(cancelar, findsNothing);
      expect(find.text('Cita cancelada.'), findsOneWidget);
      expect(agenda.consultas.length, greaterThan(consultas));
    });

    testWidgets('un motivo de solo espacios no se envía', (tester) async {
      agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
      await abrirAgenda(tester, e, agenda);
      await abrirCancelar(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Motivo'), '   ');
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(botonCancelar).enabled, isFalse);
      expect(agenda.canceladas, isEmpty);
    });

    testWidgets('«Volver» no cancela nada', (tester) async {
      agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
      await abrirAgenda(tester, e, agenda);
      await abrirCancelar(tester);
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();

      expect(cancelar, findsNothing);
      expect(agenda.canceladas, isEmpty);
      expect(find.text('Cita cancelada.'), findsNothing);
    });

    testWidgets('un 409 muestra el mensaje y al volver se relee la agenda', (
      tester,
    ) async {
      agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
      agenda.erroresAlGuardar.add(
        errorDeApi(409, 'La cita no se puede cancelar desde su estado actual'),
      );
      await abrirAgenda(tester, e, agenda);
      await abrirCancelar(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Motivo'), 'Viaje');
      await tester.pumpAndSettle();
      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();

      expect(cancelar, findsOneWidget);
      expect(
        find.text('La cita no se puede cancelar desde su estado actual'),
        findsOneWidget,
      );
      final consultas = agenda.consultas.length;
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      expect(agenda.consultas.length, greaterThan(consultas));
    });

    testWidgets('un 500 no muestra el texto crudo', (tester) async {
      agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
      agenda.erroresAlGuardar.add(errorDeApi(500, 'PSQLException'));
      await abrirAgenda(tester, e, agenda);
      await abrirCancelar(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Motivo'), 'Viaje');
      await tester.pumpAndSettle();
      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();

      expect(find.textContaining('PSQLException'), findsNothing);
    });

    for (final (codigo, texto, esperado) in [
      (403, 'Forbidden', 'No tienes permiso para hacer esto.'),
      (404, 'Cita no encontrada', 'No se encontró lo que buscas.'),
      (422, 'El motivo es obligatorio', 'El motivo es obligatorio'),
    ]) {
      testWidgets('un $codigo se explica y deja reintentar', (tester) async {
        agenda.citas = [cita(5, inicio: DateTime.utc(2026, 12, 8, 9))];
        agenda.erroresAlGuardar.add(errorDeApi(codigo, texto));
        await abrirAgenda(tester, e, agenda);
        await abrirCancelar(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Motivo'),
          'Viaje',
        );
        await tester.pumpAndSettle();
        await tester.tap(botonCancelar);
        await tester.pumpAndSettle();

        expect(cancelar, findsOneWidget);
        expect(find.text(esperado), findsOneWidget);
        expect(find.text('Cita cancelada.'), findsNothing);
        // Con el error a la vista se puede volver a intentar.
        expect(tester.widget<FilledButton>(botonCancelar).enabled, isTrue);
      });
    }

    testWidgets('solo pendientes, confirmadas y no asistidas', (tester) async {
      agenda.citas = [
        for (final (i, estado) in EstadoDeCita.values.indexed)
          cita(i + 1, inicio: DateTime.utc(2026, 12, 8, 8 + i), estado: estado),
      ];
      await abrirAgenda(tester, e, agenda);

      expect(find.byTooltip('Cancelar cita'), findsNWidgets(3));
    });

    testWidgets('un veterinario solo cancela las suyas', (tester) async {
      agenda.citas = [
        cita(
          1,
          inicio: DateTime.utc(2026, 12, 8, 9),
          veterinarioKeycloakId: 'ana',
        ),
        cita(
          2,
          inicio: DateTime.utc(2026, 12, 8, 10),
          veterinarioKeycloakId: 'beto',
        ),
      ];
      await abrirAgenda(
        tester,
        e,
        agenda,
        roles: ['veterinario'],
        sujeto: 'beto',
      );
      await abrirCancelar(tester);

      expect(find.textContaining('10:00'), findsWidgets);
      await tester.enterText(find.widgetWithText(TextField, 'Motivo'), 'Viaje');
      await tester.pumpAndSettle();
      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      expect(agenda.canceladas.single.$1, 2);
    });
  });

  group('disponibilidad', () {
    Future<void> abrirDisponibilidad(WidgetTester tester) async {
      await tester.tap(find.text('Disponibilidad'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra las franjas del backend para día, duración y agenda', (
      tester,
    ) async {
      e.configuracion.listaDeVeterinarios = [
        const Veterinario(id: 1, keycloakId: 'a', nombre: 'Dra. Ana'),
        const Veterinario(id: 2, keycloakId: 'b', nombre: 'Dr. Beto'),
      ];
      await abrirAgenda(tester, e, agenda);
      await abrirDisponibilidad(tester);
      expect(agenda.pedidasDeFranjas, isEmpty);

      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<int>, 'Veterinario'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dr. Beto').last);
      await tester.pumpAndSettle();
      expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 2, 1, 30));
      expect(find.widgetWithText(ChoiceChip, '10:00'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '11:00'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, '60 min'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: disponibilidad,
          matching: find.widgetWithText(TextField, 'Día'),
        ),
        '2026-12-09',
      );
      await tester.pumpAndSettle();
      expect(agenda.pedidasDeFranjas.last, ('2026-12-09', 2, 1, 60));
    });

    testWidgets('sin franjas lo dice', (tester) async {
      agenda.libres = [];
      await abrirAgenda(tester, e, agenda);
      await abrirDisponibilidad(tester);

      expect(find.text('No hay horarios libres ese día.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Agendar aquí'),
            )
            .enabled,
        isFalse,
      );
    });

    testWidgets('un error del backend se muestra sin el texto crudo', (
      tester,
    ) async {
      agenda.errorDeFranjas = errorDeApi(500, 'NullPointerException');
      await abrirAgenda(tester, e, agenda);
      await abrirDisponibilidad(tester);

      expect(find.textContaining('NullPointerException'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, '10:00'), findsNothing);
    });

    for (final (codigo, esperado) in [
      (403, 'No tienes permiso para hacer esto.'),
      (404, 'No se encontró lo que buscas.'),
    ]) {
      testWidgets('un $codigo al pedir franjas se explica', (tester) async {
        agenda.errorDeFranjas = errorDeApi(codigo, 'texto del servidor');
        await abrirAgenda(tester, e, agenda);
        await abrirDisponibilidad(tester);

        expect(find.text(esperado), findsOneWidget);
        expect(find.textContaining('texto del servidor'), findsNothing);
        expect(find.widgetWithText(ChoiceChip, '10:00'), findsNothing);
      });
    }

    testWidgets('«Agendar aquí» abre la nueva cita con esa franja', (
      tester,
    ) async {
      agenda.encontradas = [
        (
          mascota: const MascotaResponse(
            id: 7,
            propietarioId: 3,
            nombre: 'Luna',
            especie: Especie.gato,
            activo: true,
          ),
          propietario: 'Marta Ruiz',
        ),
      ];
      await abrirAgenda(tester, e, agenda);
      await abrirDisponibilidad(tester);
      await tester.enterText(
        find.descendant(
          of: disponibilidad,
          matching: find.widgetWithText(TextField, 'Día'),
        ),
        '2026-12-09',
      );
      await tester.tap(find.widgetWithText(ChoiceChip, '45 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '11:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Agendar aquí'));
      await tester.pumpAndSettle();

      expect(disponibilidad, findsNothing);
      final dialogoDeCita = find.byType(DialogoDeCita);
      expect(dialogoDeCita, findsOneWidget);
      expect(agenda.pedidasDeFranjas.last, ('2026-12-09', 1, 1, 45));
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '11:00'))
            .selected,
        isTrue,
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Mascota o propietario'),
        'lun',
      );
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: dialogoDeCita, matching: find.text('Luna')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Crear cita'));
      await tester.pumpAndSettle();

      expect(agenda.creadas.single['duracionMinutos'], 45);
      // La agenda va al día de la cita agendada.
      expect(find.text('miércoles 9 dic 2026'), findsOneWidget);
      expect(agenda.consultas.last.$2.desde, DateTime.utc(2026, 12, 9));
    });

    testWidgets('un veterinario consulta otra agenda pero no agenda en ella', (
      tester,
    ) async {
      e.configuracion.listaDeVeterinarios = [
        const Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana'),
        const Veterinario(id: 2, keycloakId: 'beto', nombre: 'Dr. Beto'),
      ];
      await abrirAgenda(
        tester,
        e,
        agenda,
        roles: ['veterinario'],
        sujeto: 'beto',
      );
      await abrirDisponibilidad(tester);
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<int>, 'Veterinario'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dra. Ana').last);
      await tester.pumpAndSettle();

      expect(agenda.pedidasDeFranjas.last.$2, 1);
      expect(find.widgetWithText(ChoiceChip, '10:00'), findsOneWidget);
      expect(find.text('Agendar aquí'), findsNothing);
      expect(
        find.text('Solo puedes agendar en tu propia agenda.'),
        findsOneWidget,
      );
    });
  });
}
