import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/expediente/compartidor_de_pdf.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart' show CompartidorFalso;
import 'apoyo_portal.dart';

void main() {
  late Entorno e;
  late PortalFalso portal;
  late CompartidorFalso compartidor;

  setUp(() {
    portal = PortalFalso();
    compartidor = CompartidorFalso();
    e = Entorno();
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra
      ..add(repositorioDelPortalProvider.overrideWithValue(portal))
      ..add(compartidorDePdfProvider.overrideWithValue(compartidor));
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

    testWidgets('sin mascotas lo dice sin pedir un código (#469)', (
      tester,
    ) async {
      portal.lista = [];
      await irAMascotas(tester);

      expect(
        find.text(
          'Todavía no vemos mascotas a tu nombre en esta clínica. '
          'Pregunta en la clínica para que las registren o revisen tu cuenta.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('código'), findsNothing);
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

  group('consultas de mi mascota (POR-004)', () {
    Future<void> abrirLuna(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await irAMascotas(tester);
      await tester.tap(find.text('Luna'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra fecha y motivo, y al abrirla el resto y la receta', (
      tester,
    ) async {
      portal.consultasDe = [
        ConsultaPortalResponse(
          id: 3,
          fecha: DateTime(2026, 12, 4, 23, 30),
          motivo: 'Vómito',
          diagnosticos: const ['Gastritis'],
          tratamientos: const ['Dieta blanda'],
          medicamentos: const [
            MedicamentoResponse(
              nombre: 'Omeprazol',
              dosis: '5 mg',
              frecuencia: 'cada 24 h',
              duracion: '5 días',
              indicaciones: 'En ayunas',
            ),
          ],
        ),
      ];
      await abrirLuna(tester);

      expect(portal.consultasPedidas, [9]);
      expect(find.text('04/12/2026'), findsOneWidget);
      expect(find.text('Vómito'), findsOneWidget);
      expect(find.text('Gastritis'), findsNothing);

      await tester.tap(find.text('04/12/2026'));
      await tester.pumpAndSettle();

      expect(find.text('Gastritis'), findsOneWidget);
      expect(find.text('Dieta blanda'), findsOneWidget);
      expect(find.text('Receta'), findsOneWidget);
      expect(find.text('Omeprazol: 5 mg, cada 24 h, 5 días'), findsOneWidget);
      expect(find.text('  En ayunas'), findsOneWidget);
    });

    testWidgets('sin medicamentos no muestra el apartado de receta', (
      tester,
    ) async {
      portal.consultasDe = [
        ConsultaPortalResponse(
          id: 4,
          fecha: DateTime(2026, 12, 1, 9),
          diagnosticos: const ['Sano'],
        ),
      ];
      await abrirLuna(tester);
      await tester.tap(find.text('01/12/2026'));
      await tester.pumpAndSettle();

      expect(find.text('Sin motivo anotado'), findsOneWidget);
      expect(find.text('Sano'), findsOneWidget);
      expect(find.text('Receta'), findsNothing);
      expect(find.text('Receta en PDF'), findsNothing);
      // El detalle va alineado a la izquierda, no centrado en la tarjeta.
      expect(
        tester.getTopLeft(find.text('Sano')).dx,
        lessThan(tester.getCenter(find.byType(ExpansionTile)).dx / 2),
      );
    });

    testWidgets('sin consultas cerradas lo dice', (tester) async {
      await abrirLuna(tester);

      expect(find.text('Todavía no hay consultas cerradas.'), findsOneWidget);
    });

    testWidgets('un error no tumba la ficha y deja reintentar', (tester) async {
      portal.errorDeConsultas = errorDeApi(500, 'NullPointerException en x');
      await abrirLuna(tester);

      expect(find.text('Raza: Siamés'), findsOneWidget);
      expect(find.textContaining('NullPointer'), findsNothing);
      portal.errorDeConsultas = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay consultas cerradas.'), findsOneWidget);
    });

    group('receta en PDF (EXP-009, #593)', () {
      final conReceta = ConsultaPortalResponse(
        id: 3,
        fecha: DateTime(2026, 12, 4, 23, 30),
        motivo: 'Vómito',
        medicamentos: const [
          MedicamentoResponse(
            nombre: 'Omeprazol',
            dosis: '5 mg',
            frecuencia: 'cada 24 h',
            duracion: '5 días',
          ),
        ],
      );

      Future<void> abrirConsulta(WidgetTester tester) async {
        portal.consultasDe = [conReceta];
        await abrirLuna(tester);
        await tester.tap(find.text('04/12/2026'));
        await tester.pumpAndSettle();
      }

      testWidgets('descarga la receta y la entrega para compartir', (
        tester,
      ) async {
        await abrirConsulta(tester);

        await tester.tap(find.text('Receta en PDF'));
        await tester.pumpAndSettle();

        expect(portal.recetasPedidas, [3]);
        final compartido = compartidor.compartidos.single;
        expect(compartido.nombre, 'receta-3.pdf');
        expect(compartido.bytes, [37, 80, 68, 70, 3]);
      });

      testWidgets('si falla avisa sin el texto del backend', (tester) async {
        portal.errorDeReceta = errorDeApi(500, 'NullPointerException');
        await abrirConsulta(tester);

        await tester.tap(find.text('Receta en PDF'));
        await tester.pumpAndSettle();

        expect(find.textContaining('NullPointer'), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(compartidor.compartidos, isEmpty);
        expect(find.text('Receta en PDF'), findsOneWidget);
      });

      testWidgets('mientras descarga no se puede pedir otra vez', (
        tester,
      ) async {
        portal.esperaDeReceta = Completer<void>();
        await abrirConsulta(tester);

        await tester.tap(find.text('Receta en PDF'));
        await tester.pump();
        await tester.tap(find.text('Receta en PDF'));
        await tester.pump();
        portal.esperaDeReceta!.complete();
        await tester.pumpAndSettle();

        expect(portal.recetasPedidas, [3]);
        expect(compartidor.compartidos, hasLength(1));
      });
    });
  });

  group('carnet de mi mascota (POR-003)', () {
    Future<void> abrirLuna(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await irAMascotas(tester);
      await tester.tap(find.text('Luna'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra cada dosis y marca la vencida', (tester) async {
      portal.carnetDe = [
        CarnetVacunaResponse(
          vacunaId: 1,
          vacunaNombre: 'Rabia',
          fechaAplicacion: DateTime(2026, 1, 10),
          proximaDosis: DateTime(2026, 12, 1),
          vencida: true,
        ),
        CarnetVacunaResponse(
          vacunaId: 2,
          vacunaNombre: 'Moquillo',
          fechaAplicacion: DateTime(2026, 3, 5),
          proximaDosis: DateTime(2027, 3, 5),
          vencida: false,
        ),
      ];
      await abrirLuna(tester);

      expect(find.text('Carnet de vacunación'), findsOneWidget);
      expect(portal.carnetsPedidos, [9]);
      expect(find.text('Rabia'), findsOneWidget);
      expect(find.text('Aplicada: 10/01/2026'), findsOneWidget);
      expect(find.text('Próxima dosis: 01/12/2026'), findsOneWidget);
      expect(find.text('Vencida'), findsOneWidget);
      expect(find.text('Moquillo'), findsOneWidget);
      expect(find.text('Próxima dosis: 05/03/2027'), findsOneWidget);
      expect(find.text('Próxima'), findsOneWidget);
    });

    testWidgets('una vacuna con refuerzo solo etiqueta su dosis vigente', (
      tester,
    ) async {
      portal.carnetDe = [
        CarnetVacunaResponse(
          vacunaId: 1,
          vacunaNombre: 'Rabia',
          fechaAplicacion: DateTime(2026, 1, 10),
          proximaDosis: DateTime(2027, 1, 10),
          vencida: false,
        ),
        CarnetVacunaResponse(
          vacunaId: 1,
          vacunaNombre: 'Rabia',
          fechaAplicacion: DateTime(2025, 1, 10),
          proximaDosis: DateTime(2026, 1, 10),
          vencida: false,
        ),
      ];
      await abrirLuna(tester);

      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('Próxima dosis: 10/01/2027'), findsOneWidget);
      expect(find.text('Aplicada: 10/01/2026'), findsOneWidget);
      expect(find.text('Aplicada: 10/01/2025'), findsOneWidget);
      // La dosis anterior no presenta su fecha ya superada como vigente.
      expect(find.text('Próxima dosis: 10/01/2026'), findsNothing);
    });

    testWidgets('una sola aplicación vencida sigue mostrando Vencida', (
      tester,
    ) async {
      portal.carnetDe = [
        CarnetVacunaResponse(
          vacunaId: 1,
          vacunaNombre: 'Rabia',
          fechaAplicacion: DateTime(2026, 1, 10),
          proximaDosis: DateTime(2026, 12, 1),
          vencida: true,
        ),
      ];
      await abrirLuna(tester);

      expect(find.text('Vencida'), findsOneWidget);
      expect(find.text('Próxima'), findsNothing);
      expect(find.text('Próxima dosis: 01/12/2026'), findsOneWidget);
    });

    testWidgets('una vacuna sin refuerzo y próxima sigue mostrando Próxima', (
      tester,
    ) async {
      portal.carnetDe = [
        CarnetVacunaResponse(
          vacunaId: 2,
          vacunaNombre: 'Moquillo',
          fechaAplicacion: DateTime(2026, 3, 5),
          proximaDosis: DateTime(2027, 3, 5),
          vencida: false,
        ),
      ];
      await abrirLuna(tester);

      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('Próxima dosis: 05/03/2027'), findsOneWidget);
    });

    testWidgets('una sola dosis vigente por vacuna aunque el carnet venga '
        'intercalado', (tester) async {
      portal.carnetDe = [
        CarnetVacunaResponse(
          vacunaId: 2,
          vacunaNombre: 'Moquillo',
          fechaAplicacion: DateTime(2026, 3, 5),
          proximaDosis: DateTime(2027, 3, 5),
          vencida: false,
        ),
        CarnetVacunaResponse(
          vacunaId: 1,
          vacunaNombre: 'Rabia',
          fechaAplicacion: DateTime(2026, 1, 10),
          proximaDosis: DateTime(2027, 1, 10),
          vencida: false,
        ),
        CarnetVacunaResponse(
          vacunaId: 2,
          vacunaNombre: 'Moquillo',
          fechaAplicacion: DateTime(2025, 3, 5),
          proximaDosis: DateTime(2026, 3, 5),
          vencida: false,
        ),
      ];
      await abrirLuna(tester);

      // Una etiqueta por vacuna, la de su primera fila.
      expect(find.text('Próxima'), findsNWidgets(2));
      expect(find.text('Próxima dosis: 05/03/2027'), findsOneWidget);
      expect(find.text('Próxima dosis: 10/01/2027'), findsOneWidget);
      expect(find.text('Próxima dosis: 05/03/2026'), findsNothing);

      // Y se conserva el orden recibido, sin inventar otro.
      final yMoquilloVigente = tester
          .getTopLeft(find.text('Aplicada: 05/03/2026'))
          .dy;
      final yRabia = tester.getTopLeft(find.text('Aplicada: 10/01/2026')).dy;
      final yMoquilloAnterior = tester
          .getTopLeft(find.text('Aplicada: 05/03/2025'))
          .dy;
      expect(yMoquilloVigente, lessThan(yRabia));
      expect(yRabia, lessThan(yMoquilloAnterior));
    });

    testWidgets('sin vacunas lo dice', (tester) async {
      await abrirLuna(tester);

      expect(find.text('Aún no hay vacunas registradas'), findsOneWidget);
    });

    testWidgets('un error no tumba la ficha y deja reintentar', (tester) async {
      portal.errorDelCarnet = errorDeApi(500, 'NullPointerException en x');
      await abrirLuna(tester);

      expect(find.text('Raza: Siamés'), findsOneWidget);
      expect(find.textContaining('NullPointer'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      portal.errorDelCarnet = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no hay vacunas registradas'), findsOneWidget);
    });
  });
}
