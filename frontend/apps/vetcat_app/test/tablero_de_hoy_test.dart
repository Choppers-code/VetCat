import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_cancelaciones.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_solicitudes.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_app/features/veterinario/tablero_de_hoy.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'agenda_test.dart' show AgendaFalsa, cita;
import 'alertas_de_vacunas_test.dart' show AlertasFalsas, alerta;
import 'apoyo.dart';
import 'bandeja_de_cancelaciones_test.dart' show CancelacionesFalsas, solicitud;

/// Cuenta las veces que se pidió la lista: recepción no debe pedirla.
class _CancelacionesContadas extends CancelacionesFalsas {
  int llamadas = 0;

  @override
  Future<List<SolicitudDeCancelacion>> pendientes() {
    llamadas++;
    return super.pendientes();
  }
}

/// Una cifra del encabezado, por la etiqueta que lee el lector de pantalla.
Finder cifra(String etiqueta) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == etiqueta,
);

void main() {
  // Lunes 7 de diciembre de 2026, 10:00 en el reloj del teléfono. Las citas
  // van en `DateTime.utc` porque así las entrega `InstanteEnHoraLocal`: hora
  // de pared con etiqueta UTC. Fuera de UTC las dos formas no se comparan
  // directo (#506).
  final ahora = DateTime(2026, 12, 7, 10);
  late AgendaFalsa agenda;
  late _CancelacionesContadas cancelaciones;
  late AlertasFalsas alertas;

  setUp(() {
    alertas = AlertasFalsas();
    agenda = AgendaFalsa()
      ..citas = [
        cita(
          1,
          DateTime.utc(2026, 12, 7, 9),
          estado: EstadoDeCita.atendida,
          mascotaNombre: 'Rocky',
          veterinarioKeycloakId: 'yo',
        ),
        cita(
          2,
          DateTime.utc(2026, 12, 7, 10, 30),
          mascotaNombre: 'Luna',
          motivo: 'Control',
          propietarioNombre: 'Ana Torres',
          consultorioNombre: 'Sala 1',
          veterinarioKeycloakId: 'yo',
        ),
        cita(
          3,
          DateTime.utc(2026, 12, 7, 12),
          estado: EstadoDeCita.pendiente,
          mascotaNombre: 'Milo',
          veterinarioKeycloakId: 'yo',
        ),
        cita(
          4,
          DateTime.utc(2026, 12, 7, 11),
          mascotaNombre: 'Toby',
          veterinarioKeycloakId: 'otro',
        ),
        cita(
          5,
          DateTime.utc(2026, 12, 7, 13),
          estado: EstadoDeCita.cancelada,
          mascotaNombre: 'Kira',
          veterinarioKeycloakId: 'yo',
        ),
        cita(
          6,
          DateTime.utc(2026, 12, 8, 9),
          estado: EstadoDeCita.pendiente,
          mascotaNombre: 'Nube',
          veterinarioKeycloakId: 'otro',
        ),
      ];
    cancelaciones = _CancelacionesContadas();
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: Rutas.veterinario,
      routes: [
        GoRoute(
          path: Rutas.veterinario,
          builder: (_, _) => const Scaffold(body: TableroDeHoy()),
        ),
        GoRoute(
          path: '/:resto(.*)',
          builder: (_, estado) => Scaffold(body: Text(estado.uri.path)),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        // Sin reintentos automáticos: el error se queda hasta tocar
        // «Reintentar» y la prueba no depende del reloj.
        retry: (_, _) => null,
        overrides: [
          repositorioDeAgendaProvider.overrideWithValue(agenda),
          repositorioDeCancelacionesProvider.overrideWithValue(cancelaciones),
          repositorioDeAlertasProvider.overrideWithValue(alertas),
          ahoraProvider.overrideWithValue(ahora),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
          sujetoProvider.overrideWithValue('yo'),
        ],
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('veterinario', () {
    testWidgets('ve sus citas del día, no las de otros ni las canceladas', (
      tester,
    ) async {
      await abrir(tester);

      expect(find.text('Tus citas de hoy'), findsOneWidget);
      expect(find.text('Rocky'), findsOneWidget);
      expect(find.text('Milo'), findsOneWidget);
      expect(find.text('Toby'), findsNothing);
      expect(find.text('Kira'), findsNothing);
      expect(find.text('Nube'), findsNothing);
    });

    testWidgets('destaca la siguiente cita abierta', (tester) async {
      await abrir(tester);

      expect(find.text('SIGUIENTE · en 30 min'), findsOneWidget);
      expect(find.text('Luna · Control'), findsOneWidget);
      expect(find.text('10:30 – 11:00 · Sala 1 · Ana Torres'), findsOneWidget);
    });

    testWidgets('cuenta las citas, las atendidas y las solicitudes', (
      tester,
    ) async {
      await abrir(tester);

      expect(cifra('3 citas hoy'), findsOneWidget);
      expect(cifra('1 atendidas'), findsOneWidget);
      // Pendientes desde hoy en toda la clínica, como la bandeja.
      expect(cifra('2 solicitudes'), findsOneWidget);
    });

    testWidgets('avisa de las cancelaciones pedidas y lleva a la bandeja', (
      tester,
    ) async {
      cancelaciones.lista = [
        solicitud(1, 2, 'Viaje'),
        solicitud(2, 3, 'Enfermo'),
      ];
      await abrir(tester);

      await tester.tap(find.text('2 cancelaciones pedidas por clientes'));
      await tester.pumpAndSettle();

      expect(find.text(Rutas.cancelaciones), findsOneWidget);
    });

    testWidgets('sin cancelaciones pedidas no hay aviso', (tester) async {
      await abrir(tester);

      expect(find.textContaining('cancelaci'), findsNothing);
    });
  });

  group('recepción', () {
    testWidgets('ve las citas de toda la clínica', (tester) async {
      await abrir(tester, roles: const ['recepcionista']);

      expect(find.text('Citas de hoy'), findsOneWidget);
      expect(find.text('Toby'), findsOneWidget);
      expect(cifra('4 citas hoy'), findsOneWidget);
    });

    testWidgets('no pide las cancelaciones, que son del veterinario', (
      tester,
    ) async {
      cancelaciones.lista = [solicitud(1, 2, 'Viaje')];
      await abrir(tester, roles: const ['recepcionista']);

      expect(cancelaciones.llamadas, 0);
      expect(find.textContaining('cancelaci'), findsNothing);
    });
  });

  group('aviso de vacunas vencidas', () {
    testWidgets('cuenta las vencidas y lleva a Vacunas', (tester) async {
      alertas.lista = [
        alerta(dias: -2),
        alerta(dias: -8),
        alerta(dias: 5, vencida: false),
      ];

      await abrir(tester);

      expect(find.text('2 dosis vencidas'), findsOneWidget);
      expect(find.textContaining('3 dosis'), findsNothing);

      await tester.tap(find.text('2 dosis vencidas'));
      await tester.pumpAndSettle();

      expect(find.text(Rutas.vacunas), findsOneWidget);
    });

    testWidgets('sin vencidas no enseña un cero', (tester) async {
      alertas.lista = [alerta(dias: 5, vencida: false)];

      await abrir(tester);

      expect(find.textContaining('dosis vencida'), findsNothing);
      expect(find.textContaining('0 dosis'), findsNothing);
    });

    testWidgets('la recepción no pide el contador', (tester) async {
      alertas.lista = [alerta(dias: -2)];

      await abrir(tester, roles: const ['recepcionista']);

      expect(alertas.llamadas, 0);
      expect(find.textContaining('dosis vencida'), findsNothing);
    });

    testWidgets('si falla no inventa número y ofrece reintentar', (
      tester,
    ) async {
      alertas.error = errorDeApi(500, 'detalle interno');

      await abrir(tester);

      expect(
        find.text('No se pudieron cargar las alertas de vacunas'),
        findsOneWidget,
      );
      expect(find.textContaining('dosis vencida'), findsNothing);
      expect(find.text('detalle interno'), findsNothing);

      alertas
        ..error = null
        ..lista = [alerta(dias: -1)];
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('1 dosis vencida'), findsOneWidget);
    });

    testWidgets('el administrador también lo ve', (tester) async {
      alertas.lista = [alerta(dias: -1)];

      await abrir(tester, roles: const ['clinica_admin']);

      expect(find.text('1 dosis vencida'), findsOneWidget);
    });
  });

  testWidgets('un día sin citas lo dice y ofrece agendar', (tester) async {
    agenda.citas = [];
    await abrir(tester);

    expect(find.text('No hay citas para hoy.'), findsOneWidget);
    expect(cifra('0 citas hoy'), findsOneWidget);

    await tester.tap(find.text('Agendar'));
    await tester.pumpAndSettle();
    expect(find.text(Rutas.nuevaCita), findsOneWidget);
  });

  testWidgets('un fallo no inventa cifras y se puede reintentar', (
    tester,
  ) async {
    agenda.error = errorDeApi(500, 'detalle interno');
    await abrir(tester);

    expect(find.text('detalle interno'), findsNothing);
    expect(cifra('Sin dato de citas hoy'), findsOneWidget);

    agenda.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(cifra('3 citas hoy'), findsOneWidget);
  });

  group('la hora no se congela (#506)', () {
    late DateTime reloj;

    Future<void> abrirConReloj(WidgetTester tester) async {
      reloj = DateTime(2026, 12, 7, 10);
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositorioDeAgendaProvider.overrideWithValue(agenda),
            repositorioDeCancelacionesProvider.overrideWithValue(cancelaciones),
            repositorioDeAlertasProvider.overrideWithValue(alertas),
            relojProvider.overrideWithValue(() => reloj),
            clinicaIdProvider.overrideWithValue(1),
            rolesProvider.overrideWithValue(const ['veterinario']),
            sujetoProvider.overrideWithValue('yo'),
          ],
          child: MaterialApp(
            theme: VetcatTema.claro,
            home: const Scaffold(body: TableroDeHoy()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('SIGUIENTE · en 30 min'), findsOneWidget);
    }

    testWidgets('avanza sola con el paso de los minutos', (tester) async {
      await abrirConReloj(tester);

      reloj = DateTime(2026, 12, 7, 10, 25);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();

      expect(find.text('SIGUIENTE · en 5 min'), findsOneWidget);
    });

    testWidgets('deslizar para actualizar la pone al día', (tester) async {
      await abrirConReloj(tester);

      reloj = DateTime(2026, 12, 7, 10, 25);
      // Lo mismo que deslizar hacia abajo: corre el onRefresh del tablero.
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(find.text('SIGUIENTE · en 5 min'), findsOneWidget);
    });
  });

  testWidgets('los accesos llevan a su pantalla', (tester) async {
    for (final (etiqueta, ruta) in [
      ('Nueva cita', Rutas.nuevaCita),
      ('Pacientes', Rutas.propietarios),
      ('Solicitudes', Rutas.solicitudes),
      ('Vacunas', Rutas.vacunas),
    ]) {
      await abrir(tester);

      await tester.tap(find.text(etiqueta));
      await tester.pumpAndSettle();

      expect(find.text(ruta), findsOneWidget, reason: etiqueta);
    }
  });
}
