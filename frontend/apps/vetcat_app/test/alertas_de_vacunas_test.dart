import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/alertas_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/pantalla_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'vacunas_test.dart' show VacunasFalsas;

/// Alertas en memoria: cuenta las llamadas para comprobar quién pide la API.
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

final hoy = DateTime(2026, 12, 7);

AlertaDeVacuna alerta({
  int mascotaId = 9,
  String mascota = 'Luna',
  String propietario = 'Ana Pérez',
  String vacuna = 'Rabia',
  int vacunaId = 1,
  int dias = -3,
  bool vencida = true,
  DateTime? proxima,
}) => AlertaDeVacuna(
  mascotaId: mascotaId,
  mascotaNombre: mascota,
  propietarioNombre: propietario,
  vacunaId: vacunaId,
  vacunaNombre: vacuna,
  proximaDosis: proxima ?? hoy.add(Duration(days: dias)),
  diasRestantes: dias,
  estado: vencida ? EstadoDeAlerta.vencida : EstadoDeAlerta.proxima,
);

void main() {
  late AlertasFalsas alertas;
  late VacunasFalsas catalogo;

  setUp(() {
    alertas = AlertasFalsas();
    catalogo = VacunasFalsas();
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          repositorioDeAlertasProvider.overrideWithValue(alertas),
          repositorioDeVacunasProvider.overrideWithValue(catalogo),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: GoRouter(
            initialLocation: '/veterinario/vacunas',
            routes: [
              GoRoute(
                path: '/veterinario/vacunas',
                builder: (context, state) => const PantallaDeVacunas(),
              ),
              GoRoute(
                path: '/veterinario/propietarios/mascotas/:id',
                builder: (context, state) => Scaffold(
                  body: Text('Mascota ${state.pathParameters['id']}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirAviso(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          repositorioDeAlertasProvider.overrideWithValue(alertas),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                    const Scaffold(body: AvisoDeVacunasVencidas()),
              ),
              GoRoute(
                path: '/veterinario/vacunas',
                builder: (context, state) =>
                    const Scaffold(body: Text('Sección de vacunas')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('lee la alerta del contrato', () {
    final a = AlertaDeVacuna.fromJson({
      'mascotaId': 3,
      'mascotaNombre': 'Luna',
      'propietarioNombre': 'Ana Pérez',
      'vacunaId': 7,
      'vacunaNombre': 'Rabia',
      'proximaDosis': '2026-12-01',
      'diasRestantes': -6,
      'estado': 'VENCIDA',
    });

    expect(a.mascotaId, 3);
    expect(a.mascotaNombre, 'Luna');
    expect(a.propietarioNombre, 'Ana Pérez');
    expect(a.vacunaId, 7);
    expect(a.vacunaNombre, 'Rabia');
    expect(a.proximaDosis, DateTime(2026, 12, 1));
    expect(a.diasRestantes, -6);
    expect(a.vencida, isTrue);
  });

  test('ordena vencidas primero, la más atrasada arriba, y luego próximas', () {
    final ordenadas = ordenarAlertas([
      alerta(mascota: 'Próxima lejana', dias: 20, vencida: false),
      alerta(mascota: 'Vencida reciente', dias: -1),
      alerta(mascota: 'Próxima cercana', dias: 2, vencida: false),
      alerta(mascota: 'Muy vencida', dias: -30),
    ]);

    expect(ordenadas.map((a) => a.mascotaNombre), [
      'Muy vencida',
      'Vencida reciente',
      'Próxima cercana',
      'Próxima lejana',
    ]);
  });

  test('los días se leen en palabras', () {
    expect(textoDeDias(alerta(dias: -10)), 'Vencida hace 10 días');
    expect(textoDeDias(alerta(dias: -1)), 'Vencida hace 1 día');
    expect(textoDeDias(alerta(dias: 0, vencida: false)), 'Próxima: hoy');
    expect(textoDeDias(alerta(dias: 1, vencida: false)), 'Próxima: mañana');
    expect(textoDeDias(alerta(dias: 9, vencida: false)), 'Próxima en 9 días');
  });

  testWidgets('la recepción no pide las alertas', (tester) async {
    await abrir(tester, roles: const ['recepcionista']);

    expect(alertas.llamadas, 0);
    expect(find.text('Dosis por aplicar'), findsNothing);
    expect(find.textContaining('Vencidas'), findsNothing);
  });

  testWidgets('muestra vencidas y luego próximas con sus días', (tester) async {
    alertas.lista = [
      alerta(
        mascota: 'Luna',
        vacuna: 'Rabia',
        propietario: 'Ana',
        dias: 3,
        vencida: false,
      ),
      alerta(
        mascota: 'Toby',
        vacuna: 'Parvovirus',
        propietario: 'Luis',
        dias: -4,
      ),
    ];

    await abrir(tester);

    expect(alertas.llamadas, 1);
    expect(find.text('Vencidas (1)'), findsOneWidget);
    expect(find.text('Próximas (1)'), findsOneWidget);
    expect(find.textContaining('Vencida hace 4 días'), findsOneWidget);
    expect(find.textContaining('Próxima en 3 días'), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('Vencida hace')).dy,
      lessThan(tester.getTopLeft(find.textContaining('Próxima en')).dy),
    );
  });

  testWidgets('sin alertas lo dice', (tester) async {
    await abrir(tester);

    expect(find.text('No hay dosis vencidas ni próximas.'), findsOneWidget);
  });

  testWidgets('si falla no enseña número y permite reintentar', (tester) async {
    alertas.error = errorDeApi(500, 'SQL: relación inexistente');

    await abrir(tester);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('Vencidas'), findsNothing);
    expect(find.textContaining('SQL'), findsNothing);

    alertas
      ..error = null
      ..lista = [alerta(dias: -2)];
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(alertas.llamadas, 2);
    expect(find.text('Vencidas (1)'), findsOneWidget);
  });

  testWidgets('tocar una alerta abre la ficha de la mascota', (tester) async {
    alertas.lista = [alerta(mascotaId: 42, dias: -2)];

    await abrir(tester);
    await tester.tap(find.textContaining('Luna · Rabia'));
    await tester.pumpAndSettle();

    expect(find.text('Mascota 42'), findsOneWidget);
  });

  group('aviso del tablero Hoy', () {
    testWidgets('cuenta solo las vencidas', (tester) async {
      alertas.lista = [
        alerta(dias: -2),
        alerta(dias: -8),
        alerta(dias: 5, vencida: false),
      ];

      await abrirAviso(tester);

      expect(find.text('2 dosis vencidas'), findsOneWidget);
      expect(find.textContaining('3 dosis'), findsNothing);
    });

    testWidgets('sin vencidas no ocupa espacio', (tester) async {
      alertas.lista = [alerta(dias: 5, vencida: false)];

      await abrirAviso(tester);

      expect(find.byType(Card), findsNothing);
      expect(find.textContaining('dosis vencida'), findsNothing);
    });

    testWidgets('si falla no enseña número y ofrece reintentar', (
      tester,
    ) async {
      alertas.error = errorDeApi(500, 'boom');

      await abrirAviso(tester);

      expect(
        find.text('No se pudieron cargar las alertas de vacunas'),
        findsOneWidget,
      );
      expect(find.textContaining('dosis vencida'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      alertas
        ..error = null
        ..lista = [alerta(dias: -1)];
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('1 dosis vencida'), findsOneWidget);
    });

    testWidgets('la recepción no lo ve ni pide las alertas', (tester) async {
      await abrirAviso(tester, roles: const ['recepcionista']);

      expect(alertas.llamadas, 0);
      expect(find.textContaining('dosis vencida'), findsNothing);
    });

    testWidgets('lleva a la sección de vacunas', (tester) async {
      alertas.lista = [alerta(dias: -2)];

      await abrirAviso(tester);
      await tester.tap(find.text('1 dosis vencida'));
      await tester.pumpAndSettle();

      expect(find.text('Sección de vacunas'), findsOneWidget);
    });
  });
}
