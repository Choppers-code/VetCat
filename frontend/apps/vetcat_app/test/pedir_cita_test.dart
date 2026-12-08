import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/cliente/modelos_de_pedir_cita.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/cliente/textos_del_portal.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

void main() {
  late Entorno e;
  late PortalFalso portal;

  setUp(() {
    portal = PortalFalso()
      ..franjasDe = [
        franja('2026-12-08T09:00:00-06:00', '2026-12-08T09:30:00-06:00'),
        franja(
          '2026-12-08T09:30:00-06:00',
          '2026-12-08T10:00:00-06:00',
          consultorioId: 3,
        ),
      ];
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra.addAll([
      repositorioDelPortalProvider.overrideWithValue(portal),
      relojProvider.overrideWithValue(() => DateTime(2026, 12, 8, 8)),
    ]);
  });

  Future<void> abrirPedirCita(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Citas'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pedir cita'));
    await tester.pumpAndSettle();
  }

  Future<void> elegir(WidgetTester tester, String campo, String opcion) async {
    await tester.tap(find.widgetWithText(DropdownButtonFormField<int>, campo));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  Future<void> elegirMascotaYVeterinario(WidgetTester tester) async {
    await elegir(tester, 'Mascota', 'Luna');
    await elegir(tester, 'Veterinario', 'Dra. Ruiz');
  }

  Future<void> enviar(WidgetTester tester) async {
    final boton = find.widgetWithText(FilledButton, 'Enviar solicitud');
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }

  group('pedir cita (AGE-017)', () {
    testWidgets('pide las franjas del día y manda la elegida tal cual', (
      tester,
    ) async {
      await abrirPedirCita(tester);
      expect(portal.franjasPedidas, isEmpty);

      await elegirMascotaYVeterinario(tester);
      expect(portal.franjasPedidas, [('2026-12-08', 5, 30)]);

      await tester.tap(find.text('09:30'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo (opcional)'),
        '  Vacuna anual  ',
      );
      final citasAntes = portal.pedidas.length;
      await enviar(tester);

      expect(portal.solicitudes, [
        {
          'mascotaId': 9,
          'veterinarioId': 5,
          'tipo': 'CONSULTORIO',
          'consultorioId': 3,
          'inicio': '2026-12-08T09:30:00-06:00',
          'duracionMinutos': 30,
          'motivo': 'Vacuna anual',
        },
      ]);
      expect(
        find.text('Solicitud enviada. La clínica la confirmará.'),
        findsOneWidget,
      );
      expect(find.byType(SegmentedButton<bool>), findsOneWidget);
      expect(portal.pedidas.length, greaterThan(citasAntes));
    });

    testWidgets('muestra la hora de pared de la clínica', (tester) async {
      portal.franjasDe = [
        franja('2026-12-08T23:30:00+09:00', '2026-12-09T00:00:00+09:00'),
      ];
      await abrirPedirCita(tester);
      await elegirMascotaYVeterinario(tester);

      expect(find.text('23:30'), findsOneWidget);
    });

    testWidgets('sin franjas lo dice y no deja enviar', (tester) async {
      portal.franjasDe = [];
      await abrirPedirCita(tester);
      await elegirMascotaYVeterinario(tester);

      expect(
        find.text(
          'No hay horarios libres ese día. Prueba con otro día u otro '
          'veterinario.',
        ),
        findsOneWidget,
      );
      final boton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Enviar solicitud'),
      );
      expect(boton.onPressed, isNull);
    });

    testWidgets('un rechazo del backend se muestra sin perder lo elegido', (
      tester,
    ) async {
      portal.errorAlSolicitar = errorDeApi(
        422,
        'Ya tienes 3 solicitudes pendientes',
      );
      await abrirPedirCita(tester);
      await elegirMascotaYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pumpAndSettle();
      await enviar(tester);

      expect(find.text('Ya tienes 3 solicitudes pendientes'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Dra. Ruiz'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '09:00'))
            .selected,
        isTrue,
      );

      // Se puede reintentar sin volver a elegir nada.
      portal.errorAlSolicitar = null;
      await enviar(tester);
      expect(portal.solicitudes, hasLength(2));
      expect(portal.solicitudes.last, portal.solicitudes.first);
    });

    testWidgets('si otro tomó la franja, avisa y vuelve a pedir las libres', (
      tester,
    ) async {
      portal.errorAlSolicitar = errorDeApi(409, 'El horario ya no está libre');
      await abrirPedirCita(tester);
      await elegirMascotaYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pumpAndSettle();
      await enviar(tester);

      expect(find.text('El horario ya no está libre'), findsOneWidget);
      expect(portal.franjasPedidas, hasLength(2));
    });

    testWidgets('no manda dos veces la misma solicitud', (tester) async {
      portal.esperaAlSolicitar = Completer<void>();
      await abrirPedirCita(tester);
      await elegirMascotaYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pumpAndSettle();
      final boton = find.widgetWithText(FilledButton, 'Enviar solicitud');
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pump();
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();

      expect(portal.solicitudes, hasLength(1));
      portal.esperaAlSolicitar!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('se abre a pantalla completa, sin la barra del portal', (
      tester,
    ) async {
      await abrirPedirCita(tester);

      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('un veterinario sin nombre se puede elegir igual', (
      tester,
    ) async {
      portal.veterinariosDe = [
        VeterinarioDelPortal.fromJson(const {'id': 34, 'nombre': null}),
      ];
      await abrirPedirCita(tester);
      await elegir(tester, 'Mascota', 'Luna');
      await elegir(tester, 'Veterinario', 'Veterinario 34');

      expect(portal.franjasPedidas, [('2026-12-08', 34, 30)]);
    });

    testWidgets('sin mascotas no hay a quién pedir cita', (tester) async {
      portal.lista = [];
      await abrirPedirCita(tester);

      expect(find.text(mensajeSinMascotas), findsOneWidget);
      expect(find.text('Enviar solicitud'), findsNothing);
    });
  });
}
