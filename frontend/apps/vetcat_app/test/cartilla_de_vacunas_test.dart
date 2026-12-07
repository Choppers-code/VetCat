import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/cartilla_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_aplicaciones.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'propietarios_test.dart' show luna;
import 'vacunas_test.dart' show VacunasFalsas;

VacunaAplicada aplicada(
  int id,
  int vacunaId,
  DateTime fecha, {
  int intervalo = 365,
  DateTime? ajuste,
  String? lote,
  int version = 1,
}) => VacunaAplicada(
  id: id,
  mascotaId: luna.id,
  vacunaId: vacunaId,
  fechaAplicacion: fecha,
  proximaDosisCalculada: fecha.add(Duration(days: intervalo)),
  proximaDosis: ajuste ?? fecha.add(Duration(days: intervalo)),
  proximaDosisAjustada: ajuste != null,
  lote: lote,
  version: version,
);

/// Cartilla en memoria: aplicar la agrega al principio, como la devuelve el
/// backend, y calcula la próxima dosis con el intervalo del catálogo.
class AplicacionesFalsas implements RepositorioDeAplicaciones {
  AplicacionesFalsas(this.intervalos);

  final Map<int, int> intervalos;
  List<VacunaAplicada> lista = [];
  Object? error;
  Object? errorAlGuardar;
  final pedidas = <int>[];
  final enviadas = <Map<String, Object?>>[];

  @override
  Future<List<VacunaAplicada>> cartilla(int mascotaId) async {
    pedidas.add(mascotaId);
    if (error != null) throw error!;
    return lista;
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
    enviadas.add({
      'mascotaId': mascotaId,
      'vacunaId': vacunaId,
      'fechaAplicacion': fechaAplicacion,
      'lote': lote,
      'proximaDosis': proximaDosis,
    });
    if (errorAlGuardar != null) throw errorAlGuardar!;
    final nueva = aplicada(
      lista.length + 100,
      vacunaId,
      fechaAplicacion,
      intervalo: intervalos[vacunaId]!,
      ajuste: proximaDosis,
      lote: lote,
    );
    lista = [nueva, ...lista];
    return nueva;
  }

  @override
  Future<VacunaAplicada> corregir(
    VacunaAplicada original, {
    required DateTime fechaAplicacion,
    String? lote,
    String? observaciones,
    DateTime? proximaDosis,
  }) async {
    enviadas.add({
      'id': original.id,
      'versionBase': original.version,
      'lote': lote,
    });
    if (errorAlGuardar != null) throw errorAlGuardar!;
    final nueva = aplicada(
      original.id,
      original.vacunaId,
      fechaAplicacion,
      intervalo: original.intervaloDias,
      lote: lote,
      version: original.version + 1,
    );
    lista = [for (final a in lista) a.id == original.id ? nueva : a];
    return nueva;
  }
}

void main() {
  // Lunes 7 de diciembre de 2026.
  final ahora = DateTime(2026, 12, 7, 10);
  late AplicacionesFalsas aplicaciones;
  late VacunasFalsas vacunas;

  setUp(() {
    vacunas = VacunasFalsas()
      ..lista = const [
        VacunaDelCatalogo(
          id: 1,
          nombre: 'Triple felina',
          especie: Especie.gato,
          intervaloDias: 365,
        ),
        VacunaDelCatalogo(
          id: 2,
          nombre: 'Rabia',
          especie: Especie.gato,
          intervaloDias: 365,
        ),
        VacunaDelCatalogo(
          id: 3,
          nombre: 'Parvovirus',
          especie: Especie.perro,
          intervaloDias: 30,
        ),
      ];
    aplicaciones = AplicacionesFalsas({1: 365, 2: 365, 3: 30})
      ..lista = [
        aplicada(11, 1, DateTime(2025, 11, 1), lote: 'TF-22'),
        aplicada(10, 1, DateTime(2024, 11, 1)),
        aplicada(12, 2, DateTime(2026, 6, 1)),
      ];
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
    MascotaResponse mascota = luna,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeAplicacionesProvider.overrideWithValue(aplicaciones),
          repositorioDeVacunasProvider.overrideWithValue(vacunas),
          ahoraProvider.overrideWithValue(ahora),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: Scaffold(body: CartillaDeVacunas(mascota: mascota)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('vencida cuenta solo la fecha, no la hora', () {
    expect(vencida(DateTime(2026, 12, 6), ahora), isTrue);
    expect(vencida(DateTime(2026, 12, 7), ahora), isFalse);
    expect(vencida(DateTime(2026, 12, 8), ahora), isFalse);
  });

  group('cartilla', () {
    testWidgets('agrupa por vacuna con el nombre del catálogo', (tester) async {
      await abrir(tester);

      expect(aplicaciones.pedidas, [luna.id]);
      expect(find.text('Triple felina'), findsOneWidget);
      expect(find.text('Rabia'), findsOneWidget);
      expect(find.text('Aplicada el 01/11/2025'), findsOneWidget);
      expect(find.text('Aplicada el 01/11/2024'), findsOneWidget);
      expect(
        find.text('Próxima dosis: 01/11/2026\nLote TF-22'),
        findsOneWidget,
      );
      // La más reciente arriba dentro de su grupo.
      expect(
        tester.getTopLeft(find.text('Aplicada el 01/11/2025')).dy,
        lessThan(tester.getTopLeft(find.text('Aplicada el 01/11/2024')).dy),
      );
    });

    testWidgets('solo la dosis pendiente más reciente se marca vencida', (
      tester,
    ) async {
      await abrir(tester);

      // Triple felina venció el 01/11/2026; la de 2024 ya fue reemplazada y
      // la rabia vence en 2027.
      expect(find.text('Vencida'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Aplicada el 01/11/2025'),
          matching: find.text('Vencida'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('una vacuna que ya no está en el catálogo no inventa nombre', (
      tester,
    ) async {
      aplicaciones.lista = [aplicada(1, 99, DateTime(2026, 1, 1))];
      await abrir(tester);

      expect(find.text('Vacuna sin nombre disponible'), findsOneWidget);
    });

    testWidgets('sin aplicaciones lo dice', (tester) async {
      aplicaciones.lista = [];
      await abrir(tester);

      expect(find.text('Aún no tiene vacunas registradas.'), findsOneWidget);
    });

    testWidgets('un fallo muestra el texto fijo y permite reintentar', (
      tester,
    ) async {
      aplicaciones.error = errorDeApi(500, 'detalle interno');
      await abrir(tester);

      expect(find.text('detalle interno'), findsNothing);
      aplicaciones.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Triple felina'), findsOneWidget);
    });

    testWidgets('el administrador la lee pero no aplica ni corrige', (
      tester,
    ) async {
      await abrir(tester, roles: const ['clinica_admin']);

      expect(find.text('Triple felina'), findsOneWidget);
      expect(find.text('Aplicar vacuna'), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      await tester.tap(find.text('Aplicada el 01/11/2024'));
      await tester.pumpAndSettle();
      expect(find.text('Corregir aplicación'), findsNothing);
    });

    testWidgets('a una mascota dada de baja no se le aplica', (tester) async {
      await abrir(tester, mascota: luna.copyWith(activo: false));

      expect(find.text('Aplicar vacuna'), findsNothing);
    });
  });

  group('aplicar', () {
    Future<void> abrirFormulario(WidgetTester tester) async {
      await abrir(tester);
      await tester.tap(find.text('Aplicar vacuna'));
      await tester.pumpAndSettle();
    }

    testWidgets('ofrece solo las vacunas de la especie', (tester) async {
      await abrirFormulario(tester);

      await tester.tap(find.text('Vacuna'));
      await tester.pumpAndSettle();

      expect(find.text('Triple felina'), findsWidgets);
      expect(find.text('Rabia'), findsWidgets);
      expect(find.text('Parvovirus'), findsNothing);
    });

    testWidgets('sin vacuna elegida no se envía', (tester) async {
      await abrirFormulario(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Elige la vacuna.'), findsOneWidget);
      expect(aplicaciones.enviadas, isEmpty);
    });

    testWidgets(
      'guarda con la fecha de hoy, avisa la próxima dosis y recarga',
      (tester) async {
        await abrirFormulario(tester);

        await tester.tap(find.text('Vacuna'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rabia').last);
        await tester.pumpAndSettle();
        expect(
          find.text('Próxima dosis calculada: 07/12/2027'),
          findsOneWidget,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Lote (opcional)'),
          ' RB-7 ',
        );
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();

        expect(aplicaciones.enviadas.single, {
          'mascotaId': luna.id,
          'vacunaId': 2,
          'fechaAplicacion': DateTime(2026, 12, 7),
          'lote': 'RB-7',
          'proximaDosis': null,
        });
        expect(
          find.text('Guardada. Próxima dosis: 07/12/2027'),
          findsOneWidget,
        );
        expect(find.text('Aplicada el 07/12/2026'), findsOneWidget);
        expect(aplicaciones.pedidas, [luna.id, luna.id]);
      },
    );

    testWidgets('un 422 muestra el mensaje del backend', (tester) async {
      aplicaciones.errorAlGuardar = errorDeApi(
        422,
        'La vacuna no aplica a la especie de la mascota',
      );
      await abrirFormulario(tester);
      await tester.tap(find.text('Vacuna'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rabia').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('La vacuna no aplica a la especie de la mascota'),
        findsOneWidget,
      );
      expect(find.text('Aplicar vacuna'), findsWidgets);
    });
  });

  group('corregir', () {
    Future<void> abrirCorreccion(WidgetTester tester) async {
      await abrir(tester);
      await tester.tap(find.text('Aplicada el 01/11/2025'));
      await tester.pumpAndSettle();
    }

    testWidgets('manda la versión base y conserva la vacuna', (tester) async {
      await abrirCorreccion(tester);

      expect(find.text('Corregir aplicación'), findsOneWidget);
      expect(find.text('Triple felina'), findsOneWidget);
      expect(find.text('Próxima dosis calculada: 01/11/2026'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lote (opcional)'),
        'TF-23',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(aplicaciones.enviadas.single, {
        'id': 11,
        'versionBase': 1,
        'lote': 'TF-23',
      });
      expect(
        find.text('Próxima dosis: 01/11/2026\nLote TF-23'),
        findsOneWidget,
      );
    });

    testWidgets('un 409 avisa sin perder lo escrito y recarga la cartilla', (
      tester,
    ) async {
      aplicaciones.errorAlGuardar = errorDeApi(
        409,
        'La aplicación ya tiene la versión 2; vuelve a cargarla antes de '
        'corregir',
      );
      await abrirCorreccion(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lote (opcional)'),
        'TF-23',
      );

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('ya tiene la versión 2'), findsOneWidget);
      expect(find.text('TF-23'), findsOneWidget);
      expect(find.text('Corregir aplicación'), findsOneWidget);

      // Al volver, la cartilla ya trae la versión nueva.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(aplicaciones.pedidas, [luna.id, luna.id]);
    });

    testWidgets('el ajuste debe ser posterior a la aplicación', (tester) async {
      await abrirCorreccion(tester);

      await tester.tap(find.text('Ajustar la próxima dosis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'La próxima dosis ajustada debe ser posterior a la aplicación.',
        ),
        findsOneWidget,
      );
      expect(aplicaciones.enviadas, isEmpty);
    });
  });
}
