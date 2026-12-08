import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  testWidgets('muestra los horarios agrupados por consultorio', (tester) async {
    e.configuracion.listaDeHorarios = [
      const Horario(
        id: 1,
        consultorioId: 1,
        esCierre: false,
        activo: true,
        diaSemana: 1,
        horaInicio: '09:00:00',
        horaFin: '18:00:00',
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    expect(find.text('Consultorio 1'), findsOneWidget);
    expect(find.text('Lunes · 09:00 a 18:00'), findsOneWidget);
  });

  testWidgets('crea un horario semanal', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    await tester.tap(find.text('Nuevo horario'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Desde'), '09:00');
    await tester.enterText(find.widgetWithText(TextField, 'Hasta'), '18:00');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    final creado = e.configuracion.horariosCreados.single;
    expect(creado.consultorioId, 1);
    expect(creado.diaSemana, 1);
    expect(creado.horaInicio, '09:00');
    expect(creado.horaFin, '18:00');
  });

  testWidgets('al cambiar un horario lista las citas futuras', (tester) async {
    e.configuracion.listaDeHorarios = [
      const Horario(
        id: 1,
        consultorioId: 1,
        esCierre: false,
        activo: true,
        diaSemana: 1,
        horaInicio: '09:00:00',
        horaFin: '18:00:00',
      ),
    ];
    e.configuracion.afectadas = [
      const CitaAfectada(
        id: 5,
        mascotaId: 7,
        inicio: '2026-12-10T09:00:00-06:00',
        fin: '2026-12-10T09:30:00-06:00',
        estado: 'PENDIENTE',
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hasta'), '17:00');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Citas futuras del consultorio'), findsOneWidget);
    expect(find.text('Mascota #7'), findsOneWidget);
    expect(e.configuracion.horariosEditados, isEmpty);

    await tester.tap(find.text('Guardar de todos modos'));
    await tester.pumpAndSettle();

    expect(e.configuracion.horariosEditados, hasLength(1));
  });

  testWidgets('crea el horario semanal de un veterinario', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    await tester.tap(find.text('Nuevo horario médico'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Desde'), '09:00');
    await tester.enterText(find.widgetWithText(TextField, 'Hasta'), '18:00');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    final creado = e.configuracion.horariosVeterinarioCreados.single;
    expect(creado.veterinarioId, 1);
    expect(creado.diaSemana, 1);
    expect(creado.horaInicio, '09:00');
    expect(creado.horaFin, '18:00');
  });

  testWidgets('usa el nombre del personal si /veterinarios no lo trae', (
    tester,
  ) async {
    e.configuracion.listaDeVeterinarios = [
      const Veterinario(id: 1, keycloakId: 'a'),
    ];
    e.configuracion.listaDeHorariosVeterinario = [
      const HorarioVeterinario(
        id: 1,
        veterinarioId: 1,
        diaSemana: 1,
        horaInicio: '09:00:00',
        horaFin: '18:00:00',
        activo: true,
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    expect(find.textContaining('Ana Torres'), findsOneWidget);
  });

  testWidgets('al cambiar el horario de un veterinario lista las citas', (
    tester,
  ) async {
    e.configuracion.listaDeHorariosVeterinario = [
      const HorarioVeterinario(
        id: 1,
        veterinarioId: 1,
        diaSemana: 1,
        horaInicio: '09:00:00',
        horaFin: '18:00:00',
        activo: true,
      ),
    ];
    e.configuracion.afectadas = [
      const CitaAfectada(
        id: 5,
        mascotaId: 7,
        inicio: '2026-12-10T09:00:00-06:00',
        fin: '2026-12-10T09:30:00-06:00',
        estado: 'CONFIRMADA',
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hasta'), '17:00');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Citas futuras del veterinario'), findsOneWidget);
    expect(find.text('Mascota #7'), findsOneWidget);
    expect(e.configuracion.horariosVeterinarioEditados, isEmpty);

    await tester.tap(find.text('Guardar de todos modos'));
    await tester.pumpAndSettle();

    expect(e.configuracion.horariosVeterinarioEditados, hasLength(1));
  });

  testWidgets('un 403 muestra el texto fijo', (tester) async {
    e.configuracion.errorAlListar = errorDeApi(403, 'Forbidden interno');
    await abrirConfiguracion(tester, e, pestana: 'Horarios');

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.textContaining('Forbidden interno'), findsNothing);
  });
}
