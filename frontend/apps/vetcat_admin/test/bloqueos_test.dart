import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';

import 'apoyo.dart';

String _fecha(DateTime fecha) =>
    '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  testWidgets('lista los bloqueos con su destino y motivo', (tester) async {
    e.configuracion.listaDeBloqueos = [
      const Bloqueo(
        id: 1,
        veterinarioId: 1,
        inicio: '2026-12-10T15:00:00Z',
        fin: '2026-12-10T16:00:00Z',
        motivo: 'Mantenimiento',
        activo: true,
        citasCanceladas: 0,
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    expect(find.text('Mantenimiento'), findsOneWidget);
    expect(find.textContaining('Veterinario: Dra. Ana'), findsOneWidget);
  });

  testWidgets('muestra autor y citas canceladas del bloqueo (#535)', (
    tester,
  ) async {
    e.configuracion.listaDeBloqueos = [
      Bloqueo(
        id: 2,
        veterinarioId: 1,
        inicio: '2026-12-10T15:00:00Z',
        fin: '2026-12-10T16:00:00Z',
        motivo: 'Mantenimiento',
        activo: true,
        citasCanceladas: 1,
        autorNombre: 'Dra. Ana',
        citas: [
          CitaDeBloqueo(
            id: 9,
            mascotaNombre: 'Luna',
            propietarioNombre: 'Ana',
            inicio: '2026-12-10T09:00:00-06:00',
            estado: 'CANCELADA',
          ),
        ],
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    expect(find.textContaining('por Dra. Ana'), findsOneWidget);

    await tester.tap(find.text('Mantenimiento'));
    await tester.pumpAndSettle();

    expect(find.text('Citas canceladas · Mantenimiento'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
  });

  testWidgets('antes de bloquear muestra las citas afectadas con nombres', (
    tester,
  ) async {
    final hoy = DateTime.now();
    e.configuracion.agenda = [
      CitaDeAgenda(
        id: 9,
        mascotaNombre: 'Luna',
        propietarioNombre: 'Ana',
        inicio: '${_fecha(hoy)}T10:00:00',
        fin: '${_fecha(hoy)}T10:30:00',
        estado: 'CONFIRMADA',
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.text('Nuevo bloqueo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hasta'), '11:00');
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Mantenimiento',
    );
    await tester.tap(find.text('Revisar y bloquear'));
    await tester.pumpAndSettle();

    expect(find.text('Se cancelará 1 cita'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
    expect(find.textContaining('Ana ·'), findsOneWidget);
    expect(e.configuracion.bloqueosCreados, isEmpty);

    await tester.tap(find.text('Confirmar bloqueo'));
    await tester.pumpAndSettle();

    expect(e.configuracion.bloqueosCreados.single.motivo, 'Mantenimiento');
    expect(e.configuracion.bloqueosCreados.single.veterinarioId, 1);
  });

  testWidgets('da de baja un bloqueo', (tester) async {
    e.configuracion.listaDeBloqueos = [
      const Bloqueo(
        id: 3,
        consultorioId: 1,
        inicio: '2026-12-10T15:00:00Z',
        fin: '2026-12-10T16:00:00Z',
        motivo: 'Festivo',
        activo: true,
        citasCanceladas: 0,
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.byTooltip('Dar de baja'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Dar de baja'));
    await tester.pumpAndSettle();

    expect(e.configuracion.bloqueosEliminados, [3]);
  });

  testWidgets('pide las citas con fecha y hora de pared', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.text('Nuevo bloqueo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Mantenimiento',
    );
    await tester.tap(find.text('Revisar y bloquear'));
    await tester.pumpAndSettle();

    final (desde, hasta) = e.configuracion.rangosDeAgenda.single;
    final formato = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$');
    expect(desde, matches(formato));
    expect(hasta, matches(formato));
  });

  testWidgets('sin destinos no abre el diálogo', (tester) async {
    e.configuracion.listaDeVeterinarios = [];
    e.configuracion.listaDeConsultorios = [];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.text('Nuevo bloqueo'));
    await tester.pumpAndSettle();

    expect(
      find.text('No hay consultorios ni veterinarios para bloquear.'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('sin veterinarios solo ofrece consultorios', (tester) async {
    e.configuracion.listaDeVeterinarios = [];
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.text('Nuevo bloqueo'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Veterinario'), findsNothing);
  });

  testWidgets('repite el bloqueo en varios días', (tester) async {
    final hoy = DateTime.now();
    final manana = hoy.add(const Duration(days: 1));
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    await tester.tap(find.text('Nuevo bloqueo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Vacaciones',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Repetir hasta (opcional)'),
      _fecha(manana),
    );
    await tester.tap(find.text('Revisar y bloquear'));
    await tester.pumpAndSettle();
    expect(e.configuracion.bloqueosCreados, hasLength(2));
    expect(
      e.configuracion.bloqueosCreados
          .map((bloqueo) => bloqueo.inicio.substring(0, 10))
          .toSet(),
      {_fecha(hoy), _fecha(manana)},
    );
  });

  testWidgets('un 403 muestra el texto fijo', (tester) async {
    e.configuracion.errorAlListar = errorDeApi(403, 'Forbidden interno');
    await abrirConfiguracion(tester, e, pestana: 'Bloqueos');

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.textContaining('Forbidden interno'), findsNothing);
  });
}
