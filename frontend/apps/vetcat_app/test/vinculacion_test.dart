import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;

  setUp(() {
    e = Entorno();
    e.repositorio.lista = [];
  });

  Future<void> abrirPantalla(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(find.text('Tengo un código de vinculación'));
    await tester.pumpAndSettle();
  }

  Future<void> canjear(WidgetTester tester, String codigo) async {
    await tester.enterText(find.byType(TextField), codigo);
    await tester.tap(find.text('Vincular'));
    await tester.pumpAndSettle();
  }

  group('vincular la cuenta (IDA-008)', () {
    testWidgets('sin clínicas hay un camino al código', (tester) async {
      await e.entrar(tester);

      expect(find.text(mensajeSinClinicas), findsOneWidget);
      expect(find.text('Tengo un código de vinculación'), findsOneWidget);
    });

    testWidgets('canjea el código y entra a la clínica nueva', (tester) async {
      await abrirPantalla(tester);
      // Tras el canje la clínica ya aparece en la lista del usuario.
      e.repositorio.lista = [
        clinica(1, roles: ['cliente']),
      ];

      await canjear(tester, 'AB12-CD34');

      expect(e.repositorio.canjes, ['AB12-CD34']);
      expect(e.repositorio.aperturas, [1]);
      expect(find.text('Vincular mi cuenta'), findsNothing);
      expect(find.text('Tengo un código de vinculación'), findsNothing);
    });

    testWidgets('un código rechazado muestra el mensaje del backend', (
      tester,
    ) async {
      e.repositorio.alCanjear = errorDeApi(422, 'Código inválido');
      await abrirPantalla(tester);

      await canjear(tester, 'MALO');

      expect(find.text('Código inválido'), findsOneWidget);
      expect(find.text('Vincular mi cuenta'), findsOneWidget);
      expect(e.repositorio.aperturas, isEmpty);
    });

    testWidgets('una ficha ya vinculada (409) muestra su mensaje', (
      tester,
    ) async {
      e.repositorio.alCanjear = errorDeApi(409, 'La ficha ya tiene cuenta');
      await abrirPantalla(tester);

      await canjear(tester, 'AB12');

      expect(find.text('La ficha ya tiene cuenta'), findsOneWidget);
    });

    testWidgets('otro error lleva el texto fijo, no el del servidor', (
      tester,
    ) async {
      e.repositorio.alCanjear = errorDeApi(500, 'SQL: relación inexistente');
      await abrirPantalla(tester);

      await canjear(tester, 'AB12');

      expect(find.textContaining('SQL'), findsNothing);
      expect(
        find.text(ErrorDeApi.mensajePorTipo(TipoDeError.servidor)),
        findsOneWidget,
      );
    });

    testWidgets('un código vacío no llama al servidor', (tester) async {
      await abrirPantalla(tester);

      await tester.tap(find.text('Vincular'));
      await tester.pumpAndSettle();

      expect(e.repositorio.canjes, isEmpty);
    });

    testWidgets('con varias clínicas el selector también ofrece el código', (
      tester,
    ) async {
      e.repositorio.lista = [clinica(1), clinica(2)];

      await e.entrar(tester);

      expect(find.text('Tengo un código de vinculación'), findsOneWidget);
    });
  });
}
