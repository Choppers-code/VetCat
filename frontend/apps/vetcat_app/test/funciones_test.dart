import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/veterinario/inicio.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_app/features/sesion/funciones.dart';
import 'package:vetcat_app/navegacion/permisos.dart';
import 'package:vetcat_app/navegacion/sin_portal.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  void conSesion(List<String> roles, List<String> funciones) => e.repositorio
    ..lista = [clinica(1, roles: roles)]
    ..alAbrir[1] = sesionDe(1, roles: roles, funciones: funciones);

  test('solo el portal_cliente abre el portal', () {
    expect(portalDisponible(['agenda', 'portal_cliente']), isTrue);
    expect(portalDisponible(['agenda']), isFalse);
    expect(portalDisponible(const []), isFalse);
  });

  group('portal del cliente', () {
    testWidgets('con la función, el cliente entra a su vista', (tester) async {
      conSesion(['cliente'], ['portal_cliente']);
      await e.entrar(tester);

      expect(find.text('Próximas citas'), findsOneWidget);
      expect(find.text(mensajeSinPortal), findsNothing);
    });

    testWidgets('sin la función, la vista no se abre y dice por qué', (
      tester,
    ) async {
      conSesion(['cliente'], []);
      await e.entrar(tester);

      // #439: ya está vinculado; un código no le serviría.
      expect(
        find.text(
          'Tu clínica todavía no tiene el portal del cliente. '
          'Pregúntales por él.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('código'), findsNothing);
      expect(find.text('Próximas citas'), findsNothing);
    });

    testWidgets('sin la función, otras funciones del plan no la sustituyen', (
      tester,
    ) async {
      conSesion(['cliente'], ['agenda', 'ventas']);
      await e.entrar(tester);

      expect(find.text(mensajeSinPortal), findsOneWidget);
    });

    testWidgets('el personal no pierde su vista aunque falte el portal', (
      tester,
    ) async {
      conSesion(['veterinario'], []);
      await e.entrar(tester);

      expect(find.byType(MarcoDeVeterinario), findsOneWidget);
      expect(find.text(mensajeSinPortal), findsNothing);
    });

    testWidgets('sin portal no se dibuja la campana de avisos', (tester) async {
      conSesion(['cliente'], []);
      await e.entrar(tester);

      expect(find.text(mensajeSinPortal), findsOneWidget);
      expect(find.byTooltip('Avisos'), findsNothing);
    });

    testWidgets('con portal el cliente ve la campana de avisos', (
      tester,
    ) async {
      conSesion(['cliente'], ['portal_cliente']);
      await e.entrar(tester);

      expect(find.byTooltip('Avisos'), findsOneWidget);
    });

    testWidgets(
      'cliente y personal: sin portal no se ofrece cambiar de vista',
      (tester) async {
        conSesion(['veterinario', 'cliente'], []);
        await e.entrar(tester);

        await tester.tap(menu);
        await tester.pumpAndSettle();

        expect(find.text('Cambiar de vista'), findsNothing);
      },
    );

    testWidgets('cliente y personal: con portal sí se ofrece', (tester) async {
      conSesion(['veterinario', 'cliente'], ['portal_cliente']);
      await e.entrar(tester);

      await tester.tap(menu);
      await tester.pumpAndSettle();

      expect(find.text('Cambiar de vista'), findsOneWidget);
    });
  });

  group('funciones de la sesión', () {
    testWidgets('visitas_domicilio sale de la sesión, no de un valor fijo', (
      tester,
    ) async {
      conSesion(['recepcionista'], ['visitas_domicilio']);
      await e.entrar(tester);

      final c = ProviderScope.containerOf(tester.element(find.byType(AppBar)));
      expect(c.read(visitasDomicilioProvider), isTrue);
      expect(c.read(funcionesProvider), {'visitas_domicilio'});
    });

    testWidgets('sin la función no hay visitas a domicilio', (tester) async {
      conSesion(['recepcionista'], ['agenda']);
      await e.entrar(tester);

      final c = ProviderScope.containerOf(tester.element(find.byType(AppBar)));
      expect(c.read(visitasDomicilioProvider), isFalse);
    });

    testWidgets('otra clínica no hereda las funciones de la anterior', (
      tester,
    ) async {
      e.repositorio
        ..lista = [
          clinica(1, roles: ['recepcionista']),
          clinica(2, roles: ['recepcionista']),
        ]
        ..alAbrir[1] = sesionDe(
          1,
          roles: ['recepcionista'],
          funciones: ['visitas_domicilio'],
        )
        ..alAbrir[2] = sesionDe(2, roles: ['recepcionista'], funciones: []);
      await e.entrar(tester);
      await tester.tap(find.text('Clínica 1'));
      await tester.pumpAndSettle();
      final c = ProviderScope.containerOf(tester.element(find.byType(AppBar)));
      expect(c.read(funcionesProvider), {'visitas_domicilio'});

      await tocarMenu(tester, 'Cambiar de clínica');
      await tester.tap(find.text('Clínica 2'));
      await tester.pumpAndSettle();

      expect(c.read(funcionesProvider), isEmpty);
    });
  });
}
