import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

const luna = MascotaPortalResponse(
  id: 9,
  nombre: 'Luna',
  especie: Especie.gato,
  raza: 'Siamés',
  pesoKg: 4.2,
);
const toby = MascotaPortalResponse(
  id: 11,
  nombre: 'Toby',
  especie: Especie.ave,
);

class PortalFalso implements RepositorioDelPortal {
  List<MascotaPortalResponse> lista = [luna, toby];
  Object? error;
  int llamadas = 0;

  @override
  Future<List<MascotaPortalResponse>> mascotas() async {
    llamadas++;
    if (error != null) throw error!;
    return lista;
  }

  @override
  Future<MascotaPortalResponse> mascota(int id) async {
    if (error != null) throw error!;
    return lista.firstWhere(
      (m) => m.id == id,
      orElse: () => throw errorDeApi(404, 'No encontrado'),
    );
  }
}

void main() {
  late Entorno e;
  late PortalFalso portal;

  setUp(() {
    portal = PortalFalso();
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra.add(repositorioDelPortalProvider.overrideWithValue(portal));
  });

  String ubicacion(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

  Future<void> irAMascotas(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Mascotas'),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('mis mascotas (POR-001)', () {
    testWidgets('lista las mascotas del cliente con su especie y raza', (
      tester,
    ) async {
      await irAMascotas(tester);

      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Gato · Siamés'), findsOneWidget);
      expect(find.text('Toby'), findsOneWidget);
      expect(find.text('Ave'), findsOneWidget);
      expect(find.text('Próximamente'), findsNothing);
    });

    testWidgets('sin vinculación explica cómo obtener el código', (
      tester,
    ) async {
      portal.lista = [];
      await irAMascotas(tester);

      expect(find.textContaining('código de vinculación'), findsOneWidget);
    });

    testWidgets('un 422 muestra el mensaje del plan; un 500, texto fijo', (
      tester,
    ) async {
      portal.error = errorDeApi(422, 'Tu clínica no incluye el portal.');
      await irAMascotas(tester);
      expect(find.text('Tu clínica no incluye el portal.'), findsOneWidget);

      portal.error = errorDeApi(500, 'NullPointerException en PortalService');
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('abre la ficha, deja resaltada Mascotas y «atrás» vuelve', (
      tester,
    ) async {
      await irAMascotas(tester);

      await tester.tap(find.text('Luna'));
      await tester.pumpAndSettle();

      expect(ubicacion(tester), Rutas.clienteMascota(9));
      expect(find.text('Raza: Siamés'), findsOneWidget);
      expect(find.text('Peso: 4.2 kg'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(ubicacion(tester), Rutas.clienteMascotas);
      expect(find.text('Toby'), findsOneWidget);
    });

    testWidgets('una mascota ajena o inexistente da el texto de «no existe»', (
      tester,
    ) async {
      await irAMascotas(tester);
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .go(Rutas.clienteMascota(77));
      await tester.pumpAndSettle();

      expect(find.text('Raza: Siamés'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
