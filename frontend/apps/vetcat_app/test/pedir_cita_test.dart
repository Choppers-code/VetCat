import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/cliente/pedir_cita.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/cliente/textos_del_portal.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

String _dos(int n) => n.toString().padLeft(2, '0');

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_dos(d.month)}-${_dos(d.day)}'
    'T${_dos(d.hour)}:${_dos(d.minute)}:00-06:00';

/// Franja del portal con la hora de pared de la clínica y su consultorio.
/// Por defecto, el día que la prueba usa como «hoy» (8 dic 2026).
FranjaPortalResponse franja(
  int hora,
  int minuto, {
  int consultorioId = 3,
  DateTime? fecha,
}) {
  final dia = fecha ?? DateTime(2026, 12, 8);
  final inicio = DateTime(dia.year, dia.month, dia.day, hora, minuto);
  return FranjaPortalResponse.fromJson({
    'inicio': _iso(inicio),
    'fin': _iso(inicio.add(const Duration(minutes: 30))),
    'consultorioId': consultorioId,
  });
}

/// La pantalla de destino: comprueba que «Mis citas» se refrescó al volver.
class _CitasDeVuelta extends ConsumerWidget {
  const _CitasDeVuelta();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(misCitasProvider(true))
      .when(
        loading: () => const Text('Cargando citas'),
        error: (e, _) => Text('Error: ${textoDelPortal(e)}'),
        data: (lista) => Text('Citas: ${lista.length}'),
      );
}

void main() {
  late PortalFalso portal;

  setUp(() {
    portal = PortalFalso()
      ..veterinariosDe = const [
        VeterinarioPortalResponse(id: 7, nombre: 'Dra. Paz'),
        VeterinarioPortalResponse(id: 8, nombre: 'Dr. Sol'),
      ]
      ..franjasDe = [
        franja(9, 0),
        franja(9, 30),
        franja(10, 0, consultorioId: 4),
      ];
  });

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: Rutas.clientePedirCita,
      routes: [
        GoRoute(
          path: Rutas.clientePedirCita,
          builder: (_, _) => const Scaffold(body: PantallaPedirCita()),
        ),
        GoRoute(
          path: Rutas.clienteCitas,
          builder: (_, _) => const Scaffold(body: _CitasDeVuelta()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDelPortalProvider.overrideWithValue(portal),
          clinicaIdProvider.overrideWithValue(1),
          ahoraProvider.overrideWithValue(DateTime(2026, 12, 8, 9)),
        ],
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Abre el desplegable [campo] (0 mascota, 1 veterinario) y elige [opcion].
  Future<void> elegir(WidgetTester tester, int campo, String opcion) async {
    await tester.tap(find.byType(DropdownButtonFormField<int>).at(campo));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  Future<void> elegirMascota(WidgetTester tester) => elegir(tester, 0, 'Luna');

  Future<void> elegirVeterinario(
    WidgetTester tester, [
    String nombre = 'Dra. Paz',
  ]) => elegir(tester, 1, nombre);

  Future<void> elegirFranja(WidgetTester tester, String hora) async {
    await tester.tap(find.text(hora));
    await tester.pump();
  }

  Future<void> escribirMotivo(WidgetTester tester, String motivo) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo (opcional)'),
      motivo,
    );
    await tester.pump();
  }

  FilledButton botonEnviar(WidgetTester tester) =>
      tester.widget(find.widgetWithText(FilledButton, 'Enviar solicitud'));

  group('pedir cita desde el portal (AGE-017)', () {
    testWidgets('sin veterinario no pide franjas y lo explica', (tester) async {
      await abrir(tester);
      await elegirMascota(tester);

      expect(portal.consultasDeFranjas, isEmpty);
      expect(
        find.text('Elige veterinario para ver los horarios libres.'),
        findsOneWidget,
      );
      expect(find.text('Enviar solicitud'), findsOneWidget);
      expect(botonEnviar(tester).onPressed, isNull);
    });

    testWidgets('al elegir veterinario pide las franjas del día', (
      tester,
    ) async {
      await abrir(tester);
      await elegirVeterinario(tester);

      expect(portal.consultasDeFranjas.single, (
        fecha: '2026-12-08',
        veterinarioId: 7,
        duracionMinutos: 30,
      ));
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
    });

    testWidgets('cambiar veterinario o día vuelve a pedir las franjas', (
      tester,
    ) async {
      await abrir(tester);
      await elegirVeterinario(tester);
      await elegirVeterinario(tester, 'Dr. Sol');

      expect(portal.consultasDeFranjas.last.veterinarioId, 8);

      await tester.tap(find.text('08/12/2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('10/12/2026'), findsOneWidget);
      expect(portal.consultasDeFranjas.last, (
        fecha: '2026-12-10',
        veterinarioId: 8,
        duracionMinutos: 30,
      ));
    });

    testWidgets('sin mascotas lo dice y no deja enviar', (tester) async {
      portal.lista = [];
      await abrir(tester);

      expect(find.text(mensajeSinMascotas), findsOneWidget);
      expect(find.text('¿Para cuál mascota?'), findsNothing);
    });

    testWidgets('sin veterinarios lo dice', (tester) async {
      portal.veterinariosDe = [];
      await abrir(tester);

      expect(
        find.text('No hay veterinarios disponibles en esta clínica.'),
        findsOneWidget,
      );
    });

    testWidgets('sin franjas lo dice, sin inventar horarios', (tester) async {
      portal.franjasDe = [];
      await abrir(tester);
      await elegirVeterinario(tester);

      expect(
        find.text(
          'No hay horarios libres ese día. Elige otro día o veterinario.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('un error de las franjas deja reintentar', (tester) async {
      portal.errorDeFranjas = errorDeApi(500, 'NullPointerException');
      await abrir(tester);
      await elegirVeterinario(tester);

      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      portal.errorDeFranjas = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('09:00'), findsOneWidget);
    });

    testWidgets(
      '201: manda la franja tal cual, avisa, vuelve a Mis citas y refresca',
      (tester) async {
        await abrir(tester);
        await elegirMascota(tester);
        await elegirVeterinario(tester);
        await elegirFranja(tester, '09:30');
        await escribirMotivo(tester, 'Vacuna anual');

        await tester.tap(find.text('Enviar solicitud'));
        await tester.pumpAndSettle();

        expect(portal.solicitudes.single.toJson(), {
          'mascotaId': 9,
          'veterinarioId': 7,
          'tipo': 'CONSULTORIO',
          'consultorioId': 3,
          'inicio': '2026-12-08T09:30:00-06:00',
          'duracionMinutos': 30,
          'motivo': 'Vacuna anual',
        });
        expect(
          find.text('Solicitud enviada. La clínica te confirmará la cita.'),
          findsOneWidget,
        );
        expect(find.text('Citas: 1'), findsOneWidget);
        expect(portal.pedidas, contains(true));
      },
    );

    testWidgets('422: muestra el motivo del backend y conserva lo elegido', (
      tester,
    ) async {
      portal.errorAlSolicitar = errorDeApi(
        422,
        'Ya tienes 3 citas pendientes. Cancela una o espera a que te atiendan.',
      );
      await abrir(tester);
      await elegirMascota(tester);
      await elegirVeterinario(tester);
      await elegirFranja(tester, '09:30');
      await escribirMotivo(tester, 'Vacuna anual');

      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Ya tienes 3 citas pendientes. Cancela una o espera a que te atiendan.',
        ),
        findsOneWidget,
      );
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Vacuna anual'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '09:30'))
            .selected,
        isTrue,
      );
      expect(find.text('Citas: 1'), findsNothing);
    });

    testWidgets('403 y 5xx muestran el texto fijo de la app', (tester) async {
      portal.errorAlSolicitar = errorDeApi(403, 'Detalle interno del rol');
      await abrir(tester);
      await elegirMascota(tester);
      await elegirVeterinario(tester);
      await elegirFranja(tester, '09:00');

      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();
      expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
      expect(find.text('Detalle interno del rol'), findsNothing);

      portal.errorAlSolicitar = errorDeApi(
        500,
        'NullPointerException en CitaService',
      );
      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();
      expect(
        find.text('El servidor tuvo un problema. Inténtalo más tarde.'),
        findsOneWidget,
      );
      expect(find.textContaining('NullPointer'), findsNothing);
    });
  });
}
