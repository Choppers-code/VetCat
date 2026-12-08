import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/mascotas/ficha_de_mascota.dart';
import 'package:vetcat_app/features/mascotas/repositorio_de_mascotas.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/cartilla_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/formulario_de_aplicacion.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/textos_de_vacunas.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';
import 'mascotas_test.dart' show MascotasFalso;
import 'propietarios_test.dart' show PropietariosFalso;
import 'vacunas_test.dart' show VacunasFalsas;

const rabia = VacunaDelCatalogo(
  id: 1,
  nombre: 'Rabia',
  especie: Especie.gato,
  intervaloDias: 365,
);

VacunaAplicada aplicacion({
  int id = 1,
  int vacunaId = 1,
  DateTime? fecha,
  DateTime? proxima,
  int version = 1,
  String? lote,
  bool ajustada = false,
}) {
  final aplicada = fecha ?? DateTime(2026, 1, 10);
  final siguiente = proxima ?? aplicada.add(const Duration(days: 365));
  return VacunaAplicada(
    id: id,
    mascotaId: 9,
    vacunaId: vacunaId,
    fechaAplicacion: aplicada,
    veterinarioId: 1,
    proximaDosisCalculada: aplicada.add(const Duration(days: 365)),
    proximaDosis: siguiente,
    proximaDosisAjustada: ajustada,
    version: version,
    lote: lote,
  );
}

/// Aplicaciones en memoria: la cartilla y las escrituras quedan apuntadas
/// para comprobarlas. El catálogo lo presta `VacunasFalsas` de vacunas_test.
class AplicacionesFalsas implements RepositorioDeAplicaciones {
  List<VacunaAplicada> aplicaciones = [];
  Object? errorAlLeer;
  Object? errorAlAplicar;
  Object? errorAlCorregir;
  final aplicadas = <Map<String, Object?>>[];
  final corregidas = <Map<String, Object?>>[];
  int _proximoId = 100;

  /// Si está puesto, `aplicar` espera a que se complete: deja el guardado en
  /// vuelo para probar qué pasa si se sale del formulario mientras guarda.
  Completer<void>? bloqueoAlAplicar;

  @override
  Future<List<VacunaAplicada>> cartilla(int mascotaId) async {
    if (errorAlLeer != null) throw errorAlLeer!;
    return aplicaciones;
  }

  @override
  Future<VacunaAplicada> aplicar({
    required int mascotaId,
    required int vacunaId,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) async {
    aplicadas.add({
      'mascotaId': mascotaId,
      'vacunaId': vacunaId,
      'fechaAplicacion': fechaAplicacion,
      'lote': lote,
      'observaciones': observaciones,
      'proximaDosis': proximaDosis,
    });
    final bloqueo = bloqueoAlAplicar;
    if (bloqueo != null) await bloqueo.future;
    if (errorAlAplicar != null) throw errorAlAplicar!;
    final creada = aplicacion(
      id: _proximoId++,
      vacunaId: vacunaId,
      fecha: fechaAplicacion,
      proxima: proximaDosis,
      lote: lote,
      ajustada: proximaDosis != null,
    );
    aplicaciones = [creada, ...aplicaciones];
    return creada;
  }

  @override
  Future<VacunaAplicada> corregir(
    int id, {
    required int mascotaId,
    required int vacunaId,
    required int versionBase,
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) async {
    corregidas.add({
      'id': id,
      'versionBase': versionBase,
      'fechaAplicacion': fechaAplicacion,
      'lote': lote,
      'proximaDosis': proximaDosis,
    });
    if (errorAlCorregir != null) throw errorAlCorregir!;
    final nueva = aplicacion(
      id: id,
      vacunaId: vacunaId,
      fecha: fechaAplicacion,
      proxima: proximaDosis,
      version: versionBase + 1,
      lote: lote,
      ajustada: proximaDosis != null,
    );
    aplicaciones = [
      for (final a in aplicaciones)
        if (a.id == id) nueva else a,
    ];
    return nueva;
  }
}

void main() {
  late AplicacionesFalsas vacunas;
  late VacunasFalsas catalogo;

  setUp(() {
    vacunas = AplicacionesFalsas();
    catalogo = VacunasFalsas();
  });

  Future<void> abrirCartilla(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
    DateTime? hoy,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeAplicacionesProvider.overrideWithValue(vacunas),
          repositorioDeVacunasProvider.overrideWithValue(catalogo),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: Scaffold(
            body: CartillaDeVacunas(
              mascotaId: 9,
              especie: Especie.gato,
              hoy: hoy ?? DateTime(2026, 12, 7),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirFicha(
    WidgetTester tester, {
    required List<String> roles,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeMascotasProvider.overrideWithValue(MascotasFalso()),
          repositorioDePropietariosProvider.overrideWithValue(
            PropietariosFalso(),
          ),
          repositorioDeExpedienteProvider.overrideWithValue(ExpedienteFalso()),
          repositorioDeAplicacionesProvider.overrideWithValue(vacunas),
          repositorioDeVacunasProvider.overrideWithValue(catalogo),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: const FichaDeMascota(id: 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('agrupación', () {
    test('agrupa por vacuna y ordena lo más reciente primero', () {
      final grupos = agruparPorVacuna([
        aplicacion(id: 1, vacunaId: 10, fecha: DateTime(2026, 1, 1)),
        aplicacion(id: 2, vacunaId: 20, fecha: DateTime(2026, 3, 1)),
        aplicacion(id: 3, vacunaId: 10, fecha: DateTime(2026, 5, 1)),
      ]);

      expect(grupos.map((g) => g.vacunaId), [10, 20]);
      expect(grupos.first.aplicaciones.map((a) => a.id), [3, 1]);
    });

    test('si la vacuna no está en el catálogo no inventa el nombre', () {
      expect(nombreDeVacuna(1, [rabia]), 'Rabia');
      expect(nombreDeVacuna(99, [rabia]), 'Vacuna #99');
    });
  });

  group('cartilla', () {
    testWidgets('muestra los grupos y marca las vencidas con texto', (
      tester,
    ) async {
      catalogo.lista = [rabia];
      vacunas.aplicaciones = [
        aplicacion(
          id: 1,
          fecha: DateTime(2025, 1, 10),
          proxima: DateTime(2026, 1, 10),
          ajustada: true,
        ),
        aplicacion(
          id: 2,
          fecha: DateTime(2026, 6, 10),
          proxima: DateTime(2027, 6, 10),
        ),
      ];

      await abrirCartilla(tester);

      expect(find.text('Rabia'), findsOneWidget);
      expect(find.text('Vencida'), findsOneWidget);
      expect(find.text('(ajustada a mano)'), findsOneWidget);
      final fechas = tester
          .widgetList<Text>(find.textContaining('Aplicada:'))
          .map((t) => t.data)
          .toList();
      expect(fechas, ['Aplicada: 10/06/2026', 'Aplicada: 10/01/2025']);
    });

    testWidgets('el veterinario ve aplicar y corregir', (tester) async {
      catalogo.lista = [rabia];
      vacunas.aplicaciones = [aplicacion()];

      await abrirCartilla(tester);

      expect(find.text('Aplicar vacuna'), findsOneWidget);
      expect(find.byTooltip('Corregir aplicación'), findsOneWidget);
    });

    testWidgets('el administrador lee pero no aplica ni corrige', (
      tester,
    ) async {
      catalogo.lista = [rabia];
      vacunas.aplicaciones = [aplicacion()];

      await abrirCartilla(tester, roles: const ['clinica_admin']);

      expect(find.text('Rabia'), findsOneWidget);
      expect(find.text('Aplicar vacuna'), findsNothing);
      expect(find.byTooltip('Corregir aplicación'), findsNothing);
    });

    testWidgets('si el catálogo falla, muestra el error y permite reintentar', (
      tester,
    ) async {
      catalogo.errorAlLeer = errorDeApi(500, 'No se pudo cargar');

      await abrirCartilla(tester);

      expect(find.text('Aún no hay vacunas aplicadas.'), findsNothing);
      expect(
        find.text('El servidor tuvo un problema. Inténtalo más tarde.'),
        findsOneWidget,
      );

      catalogo.errorAlLeer = null;
      catalogo.lista = [rabia];
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Aún no hay vacunas aplicadas.'), findsOneWidget);
    });

    testWidgets('si el catálogo falla no inventa Vacuna #id', (tester) async {
      catalogo.errorAlLeer = errorDeApi(500, 'No se pudo cargar');
      vacunas.aplicaciones = [aplicacion()];

      await abrirCartilla(tester);

      expect(find.text('Vacuna #1'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('una vacuna ausente del catálogo conserva Vacuna #id', (
      tester,
    ) async {
      catalogo.lista = [rabia];
      vacunas.aplicaciones = [aplicacion(vacunaId: 99)];

      await abrirCartilla(tester);

      expect(find.text('Vacuna #99'), findsOneWidget);
    });

    testWidgets('el formulario de aplicación avisa si el catálogo falla', (
      tester,
    ) async {
      catalogo.errorAlLeer = errorDeApi(500, 'No se pudo cargar');
      await abrirCartilla(tester);

      await tester.tap(find.text('Aplicar vacuna'));
      await tester.pumpAndSettle();

      final formulario = find.byType(FormularioDeAplicacion);
      expect(
        find.descendant(
          of: formulario,
          matching: find.text(
            'No hay vacunas de la especie de la mascota en el catálogo.',
          ),
        ),
        findsNothing,
      );
      final reintentar = find.descendant(
        of: formulario,
        matching: find.text('Reintentar'),
      );
      expect(reintentar, findsOneWidget);

      catalogo.errorAlLeer = null;
      catalogo.lista = [rabia];
      await tester.tap(reintentar);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: formulario, matching: find.text('Vacuna')),
        findsOneWidget,
      );
    });
  });

  group('aplicar', () {
    Future<void> aplicarRabia(WidgetTester tester) async {
      await tester.tap(find.text('Aplicar vacuna'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vacuna'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rabia').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
    }

    testWidgets('aplica y muestra la próxima dosis calculada', (tester) async {
      catalogo.lista = [rabia];
      await abrirCartilla(tester);

      await aplicarRabia(tester);

      expect(vacunas.aplicadas.single['vacunaId'], 1);
      expect(find.text('Vacuna aplicada'), findsOneWidget);
      expect(find.textContaining('Próxima dosis calculada:'), findsOneWidget);

      await tester.tap(find.text('Dejar la calculada'));
      await tester.pumpAndSettle();

      expect(find.text('Aplicar vacuna'), findsOneWidget);
    });

    testWidgets('sin ajuste, la cartilla se refresca al cerrar el diálogo', (
      tester,
    ) async {
      catalogo.lista = [rabia];
      await abrirCartilla(tester);

      await aplicarRabia(tester);
      expect(find.text('Vacuna aplicada'), findsOneWidget);

      await tester.tap(find.text('Dejar la calculada'));
      await tester.pumpAndSettle();

      expect(find.text('Aplicar vacuna'), findsOneWidget);
      expect(find.textContaining('Aplicada:'), findsOneWidget);
    });

    testWidgets('con ajuste, la cartilla se refresca después del diálogo', (
      tester,
    ) async {
      catalogo.lista = [rabia];
      await abrirCartilla(tester);
      final contenedor = ProviderScope.containerOf(
        tester.element(find.byType(CartillaDeVacunas)),
        listen: false,
      );

      await aplicarRabia(tester);
      final calculada = vacunas.aplicaciones.first.proximaDosisCalculada;
      final ajustada = DateTime(calculada.year, calculada.month, 15);

      // Una lectura con el diálogo abierto deja la cartilla con la fecha
      // calculada; el refresco posterior tiene que pisarla.
      contenedor.read(cartillaDeVacunasProvider(9));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ajustar la fecha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Ajustada a: ${fechaCorta(ajustada)}'), findsOneWidget);

      await tester.tap(find.text('Guardar ajuste'));
      await tester.pumpAndSettle();

      expect(vacunas.corregidas.single['proximaDosis'], ajustada);
      expect(
        contenedor
            .read(cartillaDeVacunasProvider(9))
            .value!
            .single
            .proximaDosis,
        ajustada,
      );
      expect(
        find.text('Próxima dosis: ${fechaCorta(ajustada)}'),
        findsOneWidget,
      );
      expect(find.text('(ajustada a mano)'), findsOneWidget);
    });

    testWidgets(
      'si se sale del formulario mientras guarda, la cartilla se refresca',
      (tester) async {
        catalogo.lista = [rabia];
        await abrirCartilla(tester);
        final bloqueo = Completer<void>();
        vacunas.bloqueoAlAplicar = bloqueo;

        await tester.tap(find.text('Aplicar vacuna'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Vacuna'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rabia').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar'));
        await tester.pump(); // el guardado queda en vuelo

        // Volver atrás desmonta el formulario antes de que llegue la respuesta.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(FormularioDeAplicacion), findsNothing);

        bloqueo.complete();
        await tester.pumpAndSettle();

        expect(find.text('Aún no hay vacunas aplicadas.'), findsNothing);
        expect(find.textContaining('Aplicada:'), findsOneWidget);
      },
    );
  });

  group('corregir', () {
    Future<void> abrirCorreccion(WidgetTester tester) async {
      catalogo.lista = [rabia];
      vacunas.aplicaciones = [aplicacion(id: 7, version: 3, lote: 'L1')];
      await abrirCartilla(tester);
      await tester.tap(find.byTooltip('Corregir aplicación'));
      await tester.pumpAndSettle();
    }

    testWidgets('un 409 avisa y conserva lo escrito', (tester) async {
      await abrirCorreccion(tester);
      vacunas.errorAlCorregir = errorDeApi(
        409,
        'La aplicación ya tiene la versión 4; vuelve a cargarla antes de '
        'corregir',
      );

      await tester.enterText(find.byType(TextField).first, 'L2');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Otra persona guardó antes'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'L2',
      );
      expect(find.text('Corregir aplicación'), findsOneWidget);
      expect(vacunas.corregidas.single['versionBase'], 3);
    });

    testWidgets('un 422 muestra el mensaje del backend', (tester) async {
      await abrirCorreccion(tester);
      vacunas.errorAlCorregir = errorDeApi(
        422,
        'La próxima dosis ajustada debe ser posterior a la fecha de aplicación',
      );

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'La próxima dosis ajustada debe ser posterior a la fecha de '
          'aplicación',
        ),
        findsOneWidget,
      );
      expect(find.text('Corregir aplicación'), findsOneWidget);
    });

    testWidgets('puede ajustar la próxima dosis a mano (VAC-004)', (
      tester,
    ) async {
      await abrirCorreccion(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Próxima dosis'), findsOneWidget);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(vacunas.corregidas.single['proximaDosis'], isNotNull);
    });
  });

  group('pestaña en la ficha', () {
    testWidgets('la recepción no ve la pestaña de vacunas', (tester) async {
      await abrirFicha(tester, roles: const ['recepcionista']);

      expect(find.text('Vacunas'), findsNothing);
      expect(find.text('Especie: Gato'), findsOneWidget);
    });

    testWidgets('el veterinario ve la pestaña y puede aplicar', (tester) async {
      await abrirFicha(tester, roles: const ['veterinario']);

      expect(find.text('Vacunas'), findsOneWidget);
      await tester.tap(find.text('Vacunas'));
      await tester.pumpAndSettle();

      expect(find.text('Aplicar vacuna'), findsOneWidget);
    });
  });
}
