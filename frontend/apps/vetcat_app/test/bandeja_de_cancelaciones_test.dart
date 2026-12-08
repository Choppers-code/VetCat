import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/bandeja_de_cancelaciones.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_cancelaciones.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'agenda_test.dart' show cita;
import 'apoyo.dart';

/// Solicitudes en memoria: resolver una la quita de las pendientes, como haría
/// el backend.
class CancelacionesFalsas implements RepositorioDeCancelaciones {
  List<SolicitudDeCancelacion> lista = [];
  Object? error;
  Completer<void>? espera;
  final aprobadas = <int>[];
  final rechazadas = <(int, String)>[];

  @override
  Future<List<SolicitudDeCancelacion>> pendientes() async => lista;

  @override
  Future<void> aprobar(int citaId) async {
    await espera?.future;
    if (error != null) throw error!;
    aprobadas.add(citaId);
    lista = [
      for (final s in lista)
        if (s.cita.id != citaId) s,
    ];
  }

  @override
  Future<void> rechazar(int citaId, {String motivo = ''}) async {
    if (error != null) throw error!;
    rechazadas.add((citaId, motivo));
    lista = [
      for (final s in lista)
        if (s.cita.id != citaId) s,
    ];
  }
}

SolicitudDeCancelacion solicitud(
  int id,
  int citaId,
  String motivo, {
  String? veterinarioNombre,
}) => SolicitudDeCancelacion(
  id: id,
  motivo: motivo,
  cita: cita(
    citaId,
    DateTime(2026, 12, 8, 10),
    mascotaNombre: 'Luna',
    propietarioNombre: 'Ana Torres',
    veterinarioNombre: veterinarioNombre,
  ),
);

void main() {
  late CancelacionesFalsas cancelaciones;

  setUp(() => cancelaciones = CancelacionesFalsas());

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeCancelacionesProvider.overrideWithValue(cancelaciones),
          clinicaIdProvider.overrideWithValue(1),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: const BandejaDeCancelaciones(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('lee la solicitud del contrato', () {
    final s = SolicitudDeCancelacion.fromJson({
      'id': 4,
      'motivo': 'Viajo',
      'solicitadaEn': '2026-12-06T10:00:00Z',
      'cita': {
        'id': 9,
        'mascotaId': 3,
        'veterinarioId': 2,
        'tipo': 'CONSULTORIO',
        'inicio': '2026-12-08T16:00:00Z',
        'fin': '2026-12-08T16:30:00Z',
        'estado': 'PENDIENTE',
      },
    });

    expect(s.id, 4);
    expect(s.motivo, 'Viajo');
    expect(s.solicitadaEn, isNotNull);
    expect(s.cita.id, 9);
  });

  testWidgets('sin solicitudes lo dice', (tester) async {
    await abrir(tester);

    expect(find.text('No hay solicitudes de cancelación.'), findsOneWidget);
  });

  testWidgets('muestra la cita y el motivo del cliente', (tester) async {
    cancelaciones.lista = [solicitud(1, 10, 'Tengo un viaje')];

    await abrir(tester);

    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Ana Torres'), findsOneWidget);
    expect(find.text('Motivo del cliente: Tengo un viaje'), findsOneWidget);
  });

  testWidgets('muestra el veterinario por nombre y respalda con el id', (
    tester,
  ) async {
    cancelaciones.lista = [
      solicitud(1, 10, 'Viaje', veterinarioNombre: 'Dra. Ana'),
      solicitud(2, 11, 'Otro viaje'),
    ];

    await abrir(tester);

    expect(find.text('Dra. Ana'), findsOneWidget);
    expect(find.text('Veterinario 2'), findsOneWidget);
  });

  testWidgets('aprobar la saca de la lista', (tester) async {
    cancelaciones.lista = [solicitud(1, 10, 'Viaje')];
    await abrir(tester);

    await tester.tap(find.text('Aprobar'));
    await tester.pumpAndSettle();

    expect(cancelaciones.aprobadas, [10]);
    expect(find.text('Luna'), findsNothing);
  });

  testWidgets('rechazar puede ir sin motivo', (tester) async {
    cancelaciones.lista = [solicitud(1, 10, 'Viaje')];
    await abrir(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Rechazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Rechazar'));
    await tester.pumpAndSettle();

    expect(cancelaciones.rechazadas, [(10, '')]);
  });

  testWidgets('rechazar con motivo lo manda', (tester) async {
    cancelaciones.lista = [solicitud(1, 10, 'Viaje')];
    await abrir(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Rechazar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Ya hay vacunas ese día ');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Rechazar'));
    await tester.pumpAndSettle();

    expect(cancelaciones.rechazadas, [(10, 'Ya hay vacunas ese día')]);
  });

  testWidgets('volver en el diálogo no rechaza', (tester) async {
    cancelaciones.lista = [solicitud(1, 10, 'Viaje')];
    await abrir(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Rechazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    expect(cancelaciones.rechazadas, isEmpty);
    expect(find.text('Luna'), findsOneWidget);
  });

  testWidgets('un 409 muestra el mensaje y deja leer de nuevo', (tester) async {
    cancelaciones
      ..lista = [solicitud(1, 10, 'Viaje')]
      ..error = errorDeApi(409, 'La solicitud ya fue resuelta.');
    await abrir(tester);

    await tester.tap(find.text('Aprobar'));
    await tester.pumpAndSettle();

    expect(find.text('La solicitud ya fue resuelta.'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
  });

  testWidgets('un 500 no enseña el texto del servidor', (tester) async {
    cancelaciones
      ..lista = [solicitud(1, 10, 'Viaje')]
      ..error = errorDeApi(500, 'SQL: relación inexistente');
    await abrir(tester);

    await tester.tap(find.text('Aprobar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('SQL'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('cerrar la pantalla mientras se aprueba no rompe', (
    tester,
  ) async {
    cancelaciones
      ..lista = [solicitud(1, 10, 'Viaje')]
      ..espera = Completer<void>();
    await abrir(tester);

    await tester.tap(find.text('Aprobar'));
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(theme: VetcatTema.claro, home: const Scaffold()),
    );
    cancelaciones.espera!.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(cancelaciones.aprobadas, [10]);
  });
}
