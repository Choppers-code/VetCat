import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirPlanes(WidgetTester tester) async {
    e.auth.alProcesar = SesionFalsa();
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Planes'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista los planes del catálogo', (tester) async {
    e.plataforma.catalogoDePlanes = [
      planDePlataforma(1, 'Básico'),
      planDePlataforma(2, 'Premium', activo: false),
    ];

    await abrirPlanes(tester);

    expect(find.text('Básico'), findsOneWidget);
    expect(find.text('Premium'), findsOneWidget);
    expect(find.text('Inactivo'), findsOneWidget);
  });

  testWidgets('crea un plan con funciones y límites', (tester) async {
    await abrirPlanes(tester);

    await tester.tap(find.text('Nuevo plan'));
    await tester.pumpAndSettle();
    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'Premium');
    await tester.enterText(campos.at(1), 'Plan completo');
    await tester.enterText(campos.at(2), 'ventas, inventario');
    await tester.enterText(campos.at(3), '20');
    await tester.enterText(campos.at(5), '100');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final creado = e.plataforma.planesCreados.single;
    expect(creado.nombre, 'Premium');
    expect(creado.funciones, ['ventas', 'inventario']);
    expect(creado.limites, {'usuarios': 20, 'mascotas': 100});
    expect(find.text('Premium'), findsOneWidget);
  });

  testWidgets('edita un plan existente', (tester) async {
    await abrirPlanes(tester);

    await tester.tap(find.byTooltip('Editar plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Básico Plus');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final (id, peticion) = e.plataforma.planesEditados.single;
    expect(id, 1);
    expect(peticion.nombre, 'Básico Plus');
  });

  testWidgets('si la lista falla, ofrece reintentar', (tester) async {
    e.plataforma.errorAlListarPlanes = errorDeApi(500, 'boom');

    await abrirPlanes(tester);

    expect(find.text('Reintentar'), findsOneWidget);
  });
}
