import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';
import 'propietarios_apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  final invitar = find.text('Invitar al portal');
  final generar = find.text('Generar código');

  Future<RepositorioDePropietariosFalso> abrirFicha(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
    List<String> funciones = const ['portal_cliente'],
    void Function(RepositorioDePropietariosFalso)? antes,
  }) async {
    final p = await abrirPropietarios(
      tester,
      e,
      roles: roles,
      funciones: funciones,
    );
    antes?.call(p);
    await buscar(tester, 'Ana');
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();
    return p;
  }

  Future<void> tocar(WidgetTester tester, Finder boton) async {
    await tester.tap(boton);
    await tester.pumpAndSettle();
  }

  group('invitar al portal (IDA-007)', () {
    testWidgets('confirma, envía y dice cuándo caduca', (tester) async {
      final p = await abrirFicha(tester);

      await tocar(tester, invitar);
      expect(find.textContaining('Se enviará a ana@correo.mx'), findsOneWidget);
      await tocar(tester, find.text('Enviar'));

      expect(p.portal.pedidos, [('invitar', 1)]);
      expect(
        find.text(
          'Invitación enviada a ana@correo.mx. El código caduca el '
          '10/12/2026 18:30.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('«Volver» no envía nada', (tester) async {
      final p = await abrirFicha(tester);

      await tocar(tester, invitar);
      await tocar(tester, find.text('Volver'));

      expect(p.portal.pedidos, isEmpty);
    });

    for (final (estado, mensaje) in [
      (409, 'Este propietario ya está vinculado a otra cuenta'),
      (422, 'El propietario no tiene correo registrado para invitarlo'),
    ]) {
      testWidgets('un $estado muestra el mensaje del backend', (tester) async {
        final p = await abrirFicha(tester);
        p.portal.errores.add(errorDeApi(estado, mensaje));

        await tocar(tester, invitar);
        await tocar(tester, find.text('Enviar'));

        expect(find.text(mensaje), findsOneWidget);
      });
    }

    testWidgets('un 503 ofrece el código manual sin el texto crudo', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.portal.errores.add(errorDeApi(503, 'SMTP caído: detalle interno'));

      await tocar(tester, invitar);
      await tocar(tester, find.text('Enviar'));

      expect(find.textContaining('Genera un código'), findsOneWidget);
      expect(find.textContaining('detalle interno'), findsNothing);
    });

    testWidgets('sin correo no se invita, pero se genera código', (
      tester,
    ) async {
      await abrirFicha(
        tester,
        antes: (p) => p.porClinica[1]![1] = propietario(1, 'Ana Torres'),
      );

      final boton = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: invitar,
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(boton.onPressed, isNull);
      expect(
        find.textContaining('Sin correo no se puede invitar'),
        findsOneWidget,
      );
      expect(generar, findsOneWidget);
    });
  });

  group('código manual (IDA-008)', () {
    testWidgets('lo muestra una vez con su caducidad', (tester) async {
      final p = await abrirFicha(tester, roles: const ['recepcionista']);

      await tocar(tester, generar);
      await tocar(tester, find.text('Generar'));

      expect(p.portal.pedidos, [('codigo', 1)]);
      expect(find.text('Código de Ana Torres'), findsOneWidget);
      expect(find.text('K7P2-9QXM'), findsOneWidget);
      expect(find.textContaining('10/12/2026 18:30'), findsOneWidget);
      await tocar(tester, find.text('Listo'));
      expect(find.text('K7P2-9QXM'), findsNothing);
    });

    testWidgets('un 409 muestra el mensaje y no abre el código', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.portal.errores.add(
        errorDeApi(409, 'Este propietario ya está vinculado a otra cuenta'),
      );

      await tocar(tester, generar);
      await tocar(tester, find.text('Generar'));

      expect(
        find.text('Este propietario ya está vinculado a otra cuenta'),
        findsOneWidget,
      );
      expect(find.text('Código de Ana Torres'), findsNothing);
    });
  });

  group('quién lo ve', () {
    testWidgets('sin la función del plan no aparece', (tester) async {
      await abrirFicha(tester, funciones: const ['ventas']);

      expect(find.text('Portal del cliente'), findsNothing);
      expect(invitar, findsNothing);
    });

    testWidgets('una ficha dada de baja no se invita', (tester) async {
      final p = await abrirPropietarios(
        tester,
        e,
        funciones: const ['portal_cliente'],
      );
      p.porClinica[1]![1] = propietario(
        1,
        'Ana Torres',
        correo: 'ana@correo.mx',
        activo: false,
      );
      await tocar(tester, find.text('Incluir dados de baja'));
      await buscar(tester, 'Ana');
      await tocar(tester, find.text('Ana Torres'));

      expect(find.text('DADO DE BAJA'), findsOneWidget);
      expect(invitar, findsNothing);
      expect(generar, findsNothing);
    });
  });
}
