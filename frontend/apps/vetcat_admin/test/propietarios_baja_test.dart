import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';
import 'propietarios_apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  final bajaDelPropietario = find.byIcon(Icons.person_off_outlined);
  final bajaDeMascota = find.byIcon(Icons.remove_circle_outline);
  final confirmar = find.widgetWithText(FilledButton, 'Dar de baja');
  final incluirDeBaja = find.text('Incluir dados de baja');

  Future<RepositorioDePropietariosFalso> abrirFicha(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
  }) async {
    final p = await abrirPropietarios(tester, e, roles: roles);
    await buscar(tester, 'Ana');
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();
    return p;
  }

  Future<void> tocar(WidgetTester tester, Finder boton) async {
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }

  /// Ana Torres de baja con Firulais, como queda tras la baja en cascada.
  void anaDeBaja(RepositorioDePropietariosFalso p) {
    p.porClinica[1]![1] = propietario(
      1,
      'Ana Torres',
      activo: false,
      mascotas: [mascota(10, 1, 'Firulais', activo: false)],
    );
  }

  group('baja del propietario (PRO-004)', () {
    testWidgets('confirma, avisa de sus mascotas y no borra nada', (
      tester,
    ) async {
      final p = await abrirFicha(tester);

      await tocar(tester, bajaDelPropietario);
      expect(find.text('Dar de baja a Ana Torres'), findsOneWidget);
      expect(
        find.text('También quedan de baja sus mascotas activas: Firulais.'),
        findsOneWidget,
      );
      expect(find.textContaining('No se borra nada'), findsOneWidget);
      expect(p.revisionesDeCitas, [
        {10},
      ]);
      await tocar(tester, confirmar);

      expect(p.cambiosDeEstado, [('baja', 1)]);
      expect(find.text('Ana Torres dado de baja.'), findsOneWidget);
      expect(find.text('DADO DE BAJA'), findsOneWidget);
      expect(find.text('Sin mascotas activas.'), findsOneWidget);
      expect(find.text('Reactivar'), findsOneWidget);
      // Se conserva todo, solo inactivo.
      final ana = p.porClinica[1]![1]!;
      expect(ana.activo, isFalse);
      expect(ana.mascotas.single.nombre, 'Firulais');
      expect(ana.mascotas.single.activo, isFalse);
    });

    testWidgets('«Volver» no da de baja', (tester) async {
      final p = await abrirFicha(tester);

      await tocar(tester, bajaDelPropietario);
      await tocar(tester, find.text('Volver'));

      expect(p.cambiosDeEstado, isEmpty);
      expect(find.text('ACTIVO'), findsOneWidget);
    });

    testWidgets('con citas futuras las lista y no deja confirmar', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.citas.addAll([
        citaFutura(5, 10, DateTime(2030, 1, 2, 10)),
        citaFutura(6, 99, DateTime(2030, 1, 3, 9)),
      ]);

      await tocar(tester, bajaDelPropietario);

      expect(find.textContaining('Tiene citas futuras'), findsOneWidget);
      expect(
        find.text('02/01/2030 10:00 · Mascota 10 · Dra. Ruiz'),
        findsOneWidget,
      );
      // La de otra mascota no se lista.
      expect(find.textContaining('Mascota 99'), findsNothing);
      expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);
      expect(p.cambiosDeEstado, isEmpty);
    });

    testWidgets('un 409 del backend muestra su mensaje y no cierra', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.erroresDeEstado.add(
        errorDeApi(409, 'Hay citas futuras; cancélalas antes de dar de baja'),
      );

      await tocar(tester, bajaDelPropietario);
      await tocar(tester, confirmar);

      expect(
        find.text('Hay citas futuras; cancélalas antes de dar de baja'),
        findsOneWidget,
      );
      expect(find.text('Dar de baja a Ana Torres'), findsOneWidget);
      expect(p.porClinica[1]![1]!.activo, isTrue);
    });

    testWidgets('si no puede revisar las citas, lo dice y deja confirmar', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.errorAlRevisarCitas = errorDeApi(500, 'detalle interno');

      await tocar(tester, bajaDelPropietario);

      expect(find.textContaining('No se pudieron revisar'), findsOneWidget);
      expect(find.textContaining('detalle interno'), findsNothing);
      await tocar(tester, confirmar);
      expect(p.cambiosDeEstado, [('baja', 1)]);
    });
  });

  group('reactivar al propietario', () {
    testWidgets('se encuentra con «Incluir dados de baja» y se reactiva '
        'sin sus mascotas', (tester) async {
      final p = await abrirPropietarios(tester, e);
      anaDeBaja(p);

      await buscar(tester, 'Ana');
      expect(find.text('Ana Torres'), findsNothing);
      await tocar(tester, incluirDeBaja);
      expect(p.conInactivos.last, isTrue);
      expect(find.text('DADO DE BAJA'), findsOneWidget);
      await tocar(tester, find.text('Ana Torres'));
      await tocar(tester, find.text('Reactivar'));

      expect(p.cambiosDeEstado, [('reactivar', 1)]);
      expect(
        find.textContaining('Sus mascotas siguen de baja'),
        findsOneWidget,
      );
      expect(find.text('ACTIVO'), findsOneWidget);
      expect(find.text('Sin mascotas activas.'), findsOneWidget);
      expect(p.porClinica[1]![1]!.mascotas.single.activo, isFalse);
    });

    testWidgets('un error al reactivar se avisa sin texto crudo', (
      tester,
    ) async {
      final p = await abrirPropietarios(tester, e);
      anaDeBaja(p);
      p.erroresDeEstado.add(errorDeApi(500, 'detalle interno'));

      await tocar(tester, incluirDeBaja);
      await buscar(tester, 'Ana');
      await tocar(tester, find.text('Ana Torres'));
      await tocar(tester, find.text('Reactivar'));

      expect(p.cambiosDeEstado, [('reactivar', 1)]);
      expect(find.textContaining('detalle interno'), findsNothing);
      expect(find.text('DADO DE BAJA'), findsOneWidget);
    });
  });

  group('baja y reactivación de la mascota (PRO-007)', () {
    testWidgets('la baja la saca de la ficha', (tester) async {
      final p = await abrirFicha(tester);

      await tocar(tester, bajaDeMascota);
      expect(find.text('Dar de baja a Firulais'), findsOneWidget);
      await tocar(tester, confirmar);

      expect(p.mascotas.guardadas.single.$1, 'baja');
      expect(p.mascotas.guardadas.single.$2, 10);
      expect(find.text('Firulais dada de baja.'), findsOneWidget);
      expect(find.text('Sin mascotas activas.'), findsOneWidget);
      expect(find.text('ACTIVO'), findsOneWidget);
    });

    testWidgets('con citas futuras no deja confirmar', (tester) async {
      final p = await abrirFicha(tester);
      p.citas.add(citaFutura(5, 10, DateTime(2030, 1, 2, 10)));

      await tocar(tester, bajaDeMascota);

      expect(p.revisionesDeCitas, [
        {10},
      ]);
      expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);
      expect(p.mascotas.guardadas, isEmpty);
    });

    testWidgets('se reactiva desde la búsqueda', (tester) async {
      final p = await abrirPropietarios(tester, e);
      p.porClinica[1]![1] = propietario(
        1,
        'Ana Torres',
        mascotas: [mascota(10, 1, 'Firulais', activo: false)],
      );

      await tocar(tester, incluirDeBaja);
      await buscar(tester, 'Firu');
      expect(find.textContaining('dada de baja'), findsOneWidget);
      await tocar(tester, find.text('Reactivar'));

      expect(p.mascotas.guardadas.single.$1, 'reactivar');
      expect(find.text('Firulais reactivada.'), findsOneWidget);
      expect(find.text('Reactivar'), findsNothing);
      expect(p.porClinica[1]![1]!.mascotas.single.activo, isTrue);
    });

    testWidgets('no se ofrece si el propietario está de baja', (tester) async {
      final p = await abrirPropietarios(tester, e);
      anaDeBaja(p);

      await tocar(tester, incluirDeBaja);
      await buscar(tester, 'Firu');

      expect(find.textContaining('dada de baja'), findsOneWidget);
      expect(find.text('Reactivar'), findsNothing);
    });
  });

  testWidgets('la recepción no da de baja ni busca lo dado de baja', (
    tester,
  ) async {
    final p = await abrirFicha(tester, roles: const ['recepcionista']);

    expect(find.text('Editar datos'), findsOneWidget);
    expect(bajaDelPropietario, findsNothing);
    expect(bajaDeMascota, findsNothing);
    await tocar(tester, find.text('Propietarios').last);
    expect(incluirDeBaja, findsNothing);
    expect(p.conInactivos, everyElement(isFalse));
  });
}
