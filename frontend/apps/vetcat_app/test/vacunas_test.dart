import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/vacunas/pantalla_de_vacunas.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';

/// Catálogo en memoria: crear y editar cambian la lista, como haría el backend.
class VacunasFalsas implements RepositorioDeVacunas {
  List<VacunaDelCatalogo> lista = [];
  Object? error;
  Object? errorAlLeer;
  final creadas = <Map<String, Object?>>[];
  final editadas = <Map<String, Object?>>[];

  @override
  Future<List<VacunaDelCatalogo>> catalogo() async {
    if (errorAlLeer != null) throw errorAlLeer!;
    return [
      for (final v in lista)
        if (v.activo) v,
    ];
  }

  @override
  Future<void> crear({
    required String nombre,
    required Especie especie,
    required int intervaloDias,
  }) async {
    if (error != null) throw error!;
    creadas.add({
      'nombre': nombre,
      'especie': especie,
      'intervaloDias': intervaloDias,
    });
    lista = [
      ...lista,
      VacunaDelCatalogo(
        id: lista.length + 1,
        nombre: nombre,
        especie: especie,
        intervaloDias: intervaloDias,
      ),
    ];
  }

  @override
  Future<void> editar(
    int id, {
    required String nombre,
    required Especie especie,
    required int intervaloDias,
    bool activo = true,
  }) async {
    if (error != null) throw error!;
    editadas.add({
      'id': id,
      'nombre': nombre,
      'intervaloDias': intervaloDias,
      'activo': activo,
    });
    lista = [
      for (final v in lista)
        if (v.id == id)
          VacunaDelCatalogo(
            id: id,
            nombre: nombre,
            especie: especie,
            intervaloDias: intervaloDias,
            activo: activo,
          )
        else
          v,
    ];
  }
}

const rabia = VacunaDelCatalogo(
  id: 1,
  nombre: 'Rabia',
  especie: Especie.perro,
  intervaloDias: 365,
);

/// Sin alertas: el catálogo no necesita red para probarse.
class SinAlertas implements RepositorioDeAlertas {
  @override
  Future<List<AlertaDeVacuna>> alertas() async => const [];
}

void main() {
  late VacunasFalsas vacunas;

  setUp(() => vacunas = VacunasFalsas());

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeVacunasProvider.overrideWithValue(vacunas),
          repositorioDeAlertasProvider.overrideWithValue(SinAlertas()),
          clinicaIdProvider.overrideWithValue(1),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: const PantallaDeVacunas(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('lee la vacuna del contrato', () {
    final v = VacunaDelCatalogo.fromJson({
      'id': 7,
      'nombre': 'Triple felina',
      'especie': 'GATO',
      'intervaloDias': 21,
      'activo': true,
      'conceptoId': null,
    });

    expect(v.nombre, 'Triple felina');
    expect(v.especie, Especie.gato);
    expect(v.intervaloDias, 21);
    expect(v.activo, isTrue);
  });

  test('lee la forma que recibe la recepción, sin id ni intervalo', () {
    final v = VacunaDelCatalogo.fromJson({
      'nombre': 'Rabia',
      'especie': 'PERRO',
      'existencia': 4,
    });

    expect(v.id, isNull);
    expect(v.intervaloDias, isNull);
    expect(v.existencia, 4);
    expect(v.activo, isTrue);
  });

  test('lee la recepción sin inventario: ni existencia', () {
    final v = VacunaDelCatalogo.fromJson({
      'nombre': 'Rabia',
      'especie': 'GATO',
    });

    expect(v.existencia, isNull);
    expect(v.especie, Especie.gato);
  });

  testWidgets('la recepción ve nombre, especie y existencia, sin editar', (
    tester,
  ) async {
    vacunas.lista = [
      const VacunaDelCatalogo(
        nombre: 'Rabia',
        especie: Especie.perro,
        existencia: 4,
      ),
      const VacunaDelCatalogo(nombre: 'Triple', especie: Especie.gato),
    ];

    await abrir(tester, roles: const ['recepcionista']);

    expect(find.text('Perro · existencia 4'), findsOneWidget);
    expect(find.text('Gato'), findsOneWidget);
    expect(find.text('Nueva vacuna'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });

  testWidgets('una vacuna sin id no se puede editar ni con permiso', (
    tester,
  ) async {
    vacunas.lista = [
      const VacunaDelCatalogo(nombre: 'Rabia', especie: Especie.perro),
    ];

    await abrir(tester);
    await tester.tap(find.text('Rabia'));
    await tester.pumpAndSettle();

    expect(find.text('Editar vacuna'), findsNothing);
  });

  testWidgets('sin vacunas lo dice', (tester) async {
    await abrir(tester);

    expect(find.text('Aún no hay vacunas en el catálogo.'), findsOneWidget);
  });

  testWidgets('lista nombre, especie e intervalo', (tester) async {
    vacunas.lista = [rabia];

    await abrir(tester);

    expect(find.text('Rabia'), findsOneWidget);
    expect(find.text('Perro · cada 365 días'), findsOneWidget);
  });

  testWidgets('un rol sin permiso no ve crear ni editar', (tester) async {
    vacunas.lista = [rabia];

    await abrir(tester, roles: const ['recepcionista']);

    expect(find.text('Rabia'), findsOneWidget);
    expect(find.text('Nueva vacuna'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });

  group('alta', () {
    Future<void> llenar(
      WidgetTester tester, {
      String nombre = 'Parvovirus',
      String intervalo = '21',
    }) async {
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, nombre);
      await tester.tap(find.text('Especie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perro').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, intervalo);
      await tester.pump();
    }

    testWidgets('crea la vacuna y vuelve a la lista', (tester) async {
      await abrir(tester);

      await llenar(tester);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(vacunas.creadas.single, {
        'nombre': 'Parvovirus',
        'especie': Especie.perro,
        'intervaloDias': 21,
      });
      expect(find.text('Perro · cada 21 días'), findsOneWidget);
      expect(find.text('Nueva vacuna'), findsOneWidget); // la lista, no el form
    });

    testWidgets('un intervalo de cero no se manda', (tester) async {
      await abrir(tester);

      await llenar(tester, intervalo: '0');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('El intervalo debe ser de al menos 1 día.'),
        findsOneWidget,
      );
      expect(vacunas.creadas, isEmpty);
    });

    testWidgets('sin nombre no se manda', (tester) async {
      await abrir(tester);

      await llenar(tester, nombre: '  ');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Escribe el nombre y elige la especie.'),
        findsOneWidget,
      );
      expect(vacunas.creadas, isEmpty);
    });

    testWidgets('un 422 muestra el mensaje del backend', (tester) async {
      vacunas.error = errorDeApi(422, 'Ya existe una vacuna con ese nombre.');
      await abrir(tester);

      await llenar(tester);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Ya existe una vacuna con ese nombre.'), findsOneWidget);
    });

    testWidgets('un 500 no enseña el texto del servidor', (tester) async {
      vacunas.error = errorDeApi(500, 'SQL: relación inexistente');
      await abrir(tester);

      await llenar(tester);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('SQL'), findsNothing);
    });
  });

  group('edición', () {
    testWidgets('precarga y guarda con el id', (tester) async {
      vacunas.lista = [rabia];
      await abrir(tester);

      await tester.tap(find.text('Rabia'));
      await tester.pumpAndSettle();
      expect(find.text('Editar vacuna'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '180');
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(vacunas.editadas.single, {
        'id': 1,
        'nombre': 'Rabia',
        'intervaloDias': 180,
        'activo': true,
      });
      expect(find.text('Perro · cada 180 días'), findsOneWidget);
    });

    testWidgets('desactivarla la saca de la lista', (tester) async {
      vacunas.lista = [rabia];
      await abrir(tester);

      await tester.tap(find.text('Rabia'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(vacunas.editadas.single['activo'], isFalse);
      expect(find.text('Rabia'), findsNothing);
    });

    testWidgets('avisa que el intervalo no recalcula dosis registradas', (
      tester,
    ) async {
      vacunas.lista = [rabia];
      await abrir(tester);

      await tester.tap(find.text('Rabia'));
      await tester.pumpAndSettle();

      expect(find.textContaining('no recalcula'), findsOneWidget);
    });
  });
}
