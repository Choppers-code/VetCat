import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/pantalla_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_alertas.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'vacunas_test.dart' show VacunasFalsas;

AlertaDeVacuna alerta(
  int mascotaId,
  String mascota,
  int dias, {
  String vacuna = 'Triple felina',
  String propietario = 'Ana Torres',
}) => AlertaDeVacuna(
  mascotaId: mascotaId,
  mascotaNombre: mascota,
  propietarioNombre: propietario,
  vacunaNombre: vacuna,
  proximaDosis: DateTime(2026, 12, 7).add(Duration(days: dias)),
  diasRestantes: dias,
  vencida: dias < 0,
);

/// Alertas en memoria; cuenta las llamadas para comprobar quién las pide.
class AlertasFalsas implements RepositorioDeAlertas {
  List<AlertaDeVacuna> lista = [];
  Object? error;
  int llamadas = 0;

  @override
  Future<List<AlertaDeVacuna>> alertas() async {
    llamadas++;
    if (error != null) throw error!;
    return lista;
  }
}

void main() {
  late AlertasFalsas alertas;

  setUp(
    () => alertas = AlertasFalsas()
      ..lista = [
        alerta(1, 'Luna', 5),
        alerta(2, 'Rocky', -3, vacuna: 'Rabia', propietario: 'Luis Gómez'),
        alerta(3, 'Milo', 0),
        alerta(4, 'Kira', -1),
      ],
  );

  test('lee la alerta del contrato', () {
    final a = AlertaDeVacuna.fromJson({
      'mascotaId': 9,
      'mascotaNombre': 'Luna',
      'propietarioNombre': 'Ana Torres',
      'vacunaId': 1,
      'vacunaNombre': 'Triple felina',
      'proximaDosis': '2026-12-01',
      'diasRestantes': -6,
      'estado': 'VENCIDA',
    });

    expect(a.mascotaId, 9);
    expect(a.proximaDosis, DateTime(2026, 12));
    expect(a.diasRestantes, -6);
    expect(a.vencida, isTrue);
  });

  test('cuándo toca se dice con palabras', () {
    expect(cuandoToca(alerta(1, 'L', -1)), 'Vencida hace 1 día');
    expect(cuandoToca(alerta(1, 'L', -4)), 'Vencida hace 4 días');
    expect(cuandoToca(alerta(1, 'L', 0)), 'Hoy');
    expect(cuandoToca(alerta(1, 'L', 1)), 'Mañana');
    expect(cuandoToca(alerta(1, 'L', 12)), 'En 12 días');
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: Rutas.vacunas,
      routes: [
        GoRoute(
          path: Rutas.vacunas,
          builder: (_, _) => const PantallaDeVacunas(),
        ),
        GoRoute(
          path: '/:resto(.*)',
          builder: (_, estado) => Scaffold(body: Text(estado.uri.path)),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeAlertasProvider.overrideWithValue(alertas),
          repositorioDeVacunasProvider.overrideWithValue(VacunasFalsas()),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('las vencidas van primero, la más atrasada arriba', (
    tester,
  ) async {
    await abrir(tester);

    final orden = [
      'Rocky · Rabia',
      'Kira · Triple felina',
      'Milo · Triple felina',
      'Luna · Triple felina',
    ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(orden, [...orden]..sort());
    expect(find.text('Luis Gómez · 04/12/2026'), findsOneWidget);
    expect(find.text('Vencida hace 3 días'), findsOneWidget);
    expect(find.text('En 5 días'), findsOneWidget);
  });

  testWidgets('tocar una alerta abre la ficha de la mascota', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Rocky · Rabia'));
    await tester.pumpAndSettle();

    expect(find.text(Rutas.mascota(2)), findsOneWidget);
  });

  testWidgets('el administrador también las ve', (tester) async {
    await abrir(tester, roles: const ['clinica_admin']);

    expect(find.text('Dosis por aplicar'), findsOneWidget);
    expect(find.text('Rocky · Rabia'), findsOneWidget);
  });

  testWidgets('la recepción no las pide ni las ve', (tester) async {
    await abrir(tester, roles: const ['recepcionista']);

    expect(alertas.llamadas, 0);
    expect(find.text('Dosis por aplicar'), findsNothing);
    expect(find.text('Catálogo de vacunas'), findsOneWidget);
  });

  testWidgets('sin alertas lo dice', (tester) async {
    alertas.lista = [];
    await abrir(tester);

    expect(find.text('No hay dosis vencidas ni próximas.'), findsOneWidget);
  });

  testWidgets('un fallo no enseña el texto del servidor y se reintenta', (
    tester,
  ) async {
    alertas.error = errorDeApi(500, 'detalle interno');
    await abrir(tester);

    expect(find.text('detalle interno'), findsNothing);
    expect(find.text('Rocky · Rabia'), findsNothing);

    alertas.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Rocky · Rabia'), findsOneWidget);
  });
}
