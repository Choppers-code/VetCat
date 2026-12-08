import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_inventario.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
    List<String> funciones = const ['ventas', 'inventario'],
    List<String> funcionesDelPlan = const ['ventas', 'inventario'],
  }) async {
    // Superficie de escritorio, como Caja: en 800×600, con la entrada de
    // Propietarios en el menú, el botón del formulario ya no recibe el toque.
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: roles.toSet());
    e.sesiones.lista = [clinica(1, roles: roles)];
    e.sesiones.alAbrir[1] = sesionDe(1, roles: roles, funciones: funciones);
    e.plan.respuesta = planDeClinica(funciones: funcionesDelPlan);
    await e.abrir(tester);
    final enlace = find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('Inventario'),
    );
    if (enlace.evaluate().isNotEmpty) {
      await tester.tap(enlace);
      await tester.pumpAndSettle();
    }
  }

  Future<void> elegirEnDropdown(WidgetTester tester, String texto) async {
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(texto).last);
    await tester.pumpAndSettle();
  }

  testWidgets('muestra los productos y marca uno como controlado', (
    tester,
  ) async {
    await abrir(tester);

    expect(find.text('Vacuna antirrábica'), findsOneWidget);
    expect(find.textContaining('Existencia: 12 dosis'), findsOneWidget);

    await tester.tap(find.text('Controlar producto'));
    await tester.pumpAndSettle();
    await elegirEnDropdown(tester, 'Alimento premium');
    await tester.enterText(find.byType(TextFormField).at(0), 'kg');
    await tester.enterText(find.byType(TextFormField).at(1), '3');
    await tester.tap(find.text('Guardar producto'));
    await tester.pumpAndSettle();

    expect(e.inventario.configurados, [(2, 'kg', 3, false)]);
  });

  testWidgets('registra una entrada de stock', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), '4');
    await tester.enterText(find.byType(TextFormField).at(1), '2099-12-31');
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar entrada'));
    await tester.pumpAndSettle();

    expect(e.inventario.entradas, [(1, 4, '2099-12-31')]);
  });

  testWidgets('oculta el módulo si el plan no incluye inventario', (
    tester,
  ) async {
    await abrir(tester, funciones: ['ventas'], funcionesDelPlan: ['ventas']);

    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Inventario'),
      ),
      findsNothing,
    );
  });

  testWidgets('avisa si la sesión trae inventario pero el plan ya no', (
    tester,
  ) async {
    await abrir(tester, funcionesDelPlan: ['ventas']);

    expect(find.text('Inventario no disponible'), findsOneWidget);
  });

  testWidgets('la recepcionista solo registra entradas', (tester) async {
    await abrir(tester, roles: ['recepcionista']);

    expect(find.text('Controlar producto'), findsNothing);
    expect(e.inventario.consultasDeProductos, 0);

    await elegirEnDropdown(tester, 'Vacuna antirrábica');
    await tester.enterText(find.byType(TextFormField).at(0), '2');
    await tester.enterText(find.byType(TextFormField).at(1), '2099-12-31');
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar entrada'));
    await tester.pumpAndSettle();

    expect(e.inventario.entradas, [(1, 2, '2099-12-31')]);
  });

  testWidgets('un 403 al registrar una entrada se muestra', (tester) async {
    e.inventario.errorAlRegistrarEntrada = errorDeApi(403, 'prohibido');
    await abrir(tester, roles: ['recepcionista']);

    await elegirEnDropdown(tester, 'Vacuna antirrábica');
    await tester.enterText(find.byType(TextFormField).at(0), '2');
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar entrada'));
    await tester.pumpAndSettle();

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(e.inventario.entradas, isEmpty);
  });

  testWidgets('ajusta el stock con motivo', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(2), '-2');
    await tester.ensureVisible(find.text('Guardar ajuste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar ajuste'));
    await tester.pumpAndSettle();

    expect(e.inventario.ajustes, [(1, -2, 'Conteo físico')]);
  });

  testWidgets('muestra el historial con saldo y autor', (tester) async {
    e.inventario.historial = [
      const MovimientoDeInventario(
        id: 1,
        productoId: 1,
        tipo: 'AJUSTE',
        cantidad: -2,
        saldo: 10,
        autor: '00000000-0000-0000-0000-000000000001',
        ocurridoEn: '2026-12-07T10:30:00Z',
        motivo: 'Merma',
      ),
    ];
    await abrir(tester);
    await tester.tap(find.text('Vacuna antirrábica'));
    await tester.pumpAndSettle();

    expect(find.text('Ajuste · -2 dosis'), findsOneWidget);
    expect(find.textContaining('Saldo: 10 dosis'), findsOneWidget);
    expect(find.textContaining('Motivo: Merma'), findsOneWidget);
  });

  testWidgets('muestra alertas y retira lo caducado', (tester) async {
    e.inventario.alertasDeStock = [
      const AlertaDeStockBajo(productoId: 1, existencia: 2, stockMinimo: 5),
    ];
    e.inventario.alertasDeCaducidad = [
      const AlertaDeCaducidad(
        productoId: 1,
        entradaId: 7,
        fechaCaducidad: '2099-12-10',
        restante: 3,
        diasRestantes: 3,
      ),
      const AlertaDeCaducidad(
        productoId: 1,
        entradaId: 8,
        fechaCaducidad: '2020-01-01',
        restante: 1,
        diasRestantes: -6,
      ),
    ];
    await abrir(tester);
    await tester.tap(find.text('Alertas'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Existencia: 2 dosis'), findsOneWidget);
    expect(find.textContaining('Vence en 3 día(s)'), findsOneWidget);
    expect(find.textContaining('Caducada hace 6 día(s)'), findsOneWidget);

    await tester.tap(find.text('Retirar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirar existencias'));
    await tester.pumpAndSettle();

    expect(e.inventario.retiradas, [8]);
  });
}
