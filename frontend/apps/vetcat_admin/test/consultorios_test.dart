import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  testWidgets('muestra los consultorios de la clínica', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    expect(find.text('Consultorio 1'), findsOneWidget);
    expect(find.text('Activo'), findsOneWidget);
  });

  testWidgets('crea un consultorio', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    await tester.tap(find.text('Nuevo consultorio'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre'),
      'Consultorio 2',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(e.configuracion.consultoriosCreados, ['Consultorio 2']);
  });

  testWidgets('antes de desactivar lista las citas futuras', (tester) async {
    e.configuracion.afectadas = [
      const CitaAfectada(
        id: 5,
        mascotaId: 7,
        inicio: '2026-12-10T09:00:00-06:00',
        fin: '2026-12-10T09:30:00-06:00',
        estado: 'CONFIRMADA',
      ),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('El consultorio tiene citas futuras'), findsOneWidget);
    expect(find.text('Mascota #7'), findsOneWidget);
    expect(e.configuracion.consultoriosEditados, isEmpty);

    await tester.tap(find.text('Desactivar de todos modos'));
    await tester.pumpAndSettle();

    expect(e.configuracion.consultoriosEditados.single.$3, isFalse);
  });

  testWidgets('un nombre vacío no se manda', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    await tester.tap(find.text('Nuevo consultorio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Escribe el nombre del consultorio.'), findsOneWidget);
    expect(e.configuracion.consultoriosCreados, isEmpty);
  });

  testWidgets('un error al guardar se muestra en el diálogo', (tester) async {
    e.configuracion.errorAlGuardarConsultorio = errorDeApi(
      422,
      'El consultorio ya existe',
    );
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    await tester.tap(find.text('Nuevo consultorio'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre'),
      'Consultorio 2',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('El consultorio ya existe'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('reactiva un consultorio sin listar citas', (tester) async {
    e.configuracion.listaDeConsultorios = [
      const Consultorio(id: 1, nombre: 'Consultorio 1', activo: false),
    ];
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(e.configuracion.consultoriosEditados.single.$3, isTrue);
    expect(find.text('El consultorio tiene citas futuras'), findsNothing);
  });

  testWidgets('un 403 muestra el texto fijo', (tester) async {
    e.configuracion.errorAlListar = errorDeApi(403, 'Forbidden interno');
    await abrirConfiguracion(tester, e, pestana: 'Consultorios');

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.textContaining('Forbidden interno'), findsNothing);
  });
}
