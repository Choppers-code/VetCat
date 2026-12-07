import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/expediente/historial_clinico.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';

ConsultaResumenResponse consulta(
  int id, {
  String? motivo,
  String? diagnostico,
  DateTime? abiertaEn,
}) => ConsultaResumenResponse(
  id: id,
  abiertaEn: abiertaEn ?? DateTime.utc(2026, 12, 3, 16, 30),
  motivo: motivo,
  diagnostico: diagnostico,
);

void main() {
  late ExpedienteFalso expediente;
  setUp(() => expediente = ExpedienteFalso());

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
    int clinica = 1,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeExpedienteProvider.overrideWithValue(expediente),
          rolesProvider.overrideWithValue(roles),
          clinicaIdProvider.overrideWithValue(clinica),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                    const Scaffold(body: HistorialClinico(mascotaId: 9)),
              ),
              GoRoute(
                path: '/veterinario/consultas/:id',
                builder: (context, state) => Scaffold(
                  body: Text('Consulta ${state.pathParameters['id']}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('historial clínico (EXP-007)', () {
    testWidgets('lista las consultas con motivo y diagnóstico', (tester) async {
      expediente.consultas = [
        consulta(2, motivo: 'Vómito', diagnostico: 'Gastritis'),
        consulta(1),
      ];
      await abrir(tester);

      expect(expediente.leidos, [9]);
      expect(find.text('Vómito\nDiagnóstico: Gastritis'), findsOneWidget);
      expect(find.text('Sin motivo registrado'), findsOneWidget);
    });

    testWidgets('sin consultas lo dice', (tester) async {
      await abrir(tester);
      expect(find.text('Aún no hay consultas.'), findsOneWidget);
    });

    testWidgets('quien no es veterinario ni admin no pide ni ve nada clínico', (
      tester,
    ) async {
      expediente.consultas = [consulta(1, motivo: 'Secreto')];
      await abrir(tester, roles: const ['recepcionista']);

      expect(expediente.leidos, isEmpty);
      expect(find.text('Historial clínico'), findsNothing);
      expect(find.text('Secreto'), findsNothing);
    });

    testWidgets('el administrador lee pero no puede abrir consultas', (
      tester,
    ) async {
      await abrir(tester, roles: const ['clinica_admin']);

      expect(find.text('Historial clínico'), findsOneWidget);
      expect(find.text('Nueva consulta'), findsNothing);
    });

    testWidgets('el veterinario abre una consulta y va a ella', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Nueva consulta'));
      await tester.pumpAndSettle();

      expect(expediente.abiertas, [9]);
      expect(expediente.leidos, [9, 9]);
      expect(find.text('Consulta 1'), findsOneWidget);
    });

    testWidgets('tocar una consulta del historial la abre', (tester) async {
      expediente.consultas = [consulta(7, motivo: 'Vómito')];
      await abrir(tester);
      await tester.tap(find.text('Vómito'));
      await tester.pumpAndSettle();

      expect(find.text('Consulta 7'), findsOneWidget);
      expect(Rutas.consulta(7), '/veterinario/consultas/7');
    });

    testWidgets('un 409 al abrir muestra el mensaje del dominio', (
      tester,
    ) async {
      expediente.errorAlAbrir = errorDeApi(409, 'La cita ya tiene consulta.');
      await abrir(tester);
      await tester.tap(find.text('Nueva consulta'));
      await tester.pumpAndSettle();

      expect(find.text('La cita ya tiene consulta.'), findsOneWidget);
    });

    testWidgets('un 403 al leer dice que no hay permiso, sin contenido', (
      tester,
    ) async {
      expediente.errorAlLeer = errorDeApi(403, 'Detalle interno del servidor');
      await abrir(tester);

      expect(find.textContaining('Detalle interno'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
