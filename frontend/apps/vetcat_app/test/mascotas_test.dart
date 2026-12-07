import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/veterinario/tablero_de_hoy.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/mascotas/ficha_de_mascota.dart';
import 'package:vetcat_app/features/mascotas/repositorio_de_mascotas.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_aplicaciones.dart';
import 'package:vetcat_app/features/vacunas/repositorio_de_vacunas.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';
import 'cartilla_de_vacunas_test.dart' show AplicacionesFalsas, aplicada;
import 'propietarios_test.dart' show PropietariosFalso, ana, luna;
import 'vacunas_test.dart' show VacunasFalsas;

class MascotasFalso implements RepositorioDeMascotas {
  MascotaResponse respuesta = luna.copyWith(
    sexo: Sexo.hembra,
    fechaNacimiento: DateTime(2022, 3, 5),
    pesoKg: 4.5,
    notas: 'Tímida',
  );
  Object? error;
  final consultas = <int>[];

  @override
  Future<MascotaResponse> ficha(int id) async {
    consultas.add(id);
    if (error != null) throw error!;
    return respuesta;
  }
}

void main() {
  group('edad', () {
    final hoy = DateTime(2026, 12, 7);
    test('en años y en meses, sin inventar una futura', () {
      expect(edadDe(DateTime(2022, 3, 5), hoy), '4 años');
      expect(edadDe(DateTime(2025, 12, 7), hoy), '1 año');
      expect(edadDe(DateTime(2025, 12, 8), hoy), '11 meses');
      expect(edadDe(DateTime(2026, 11, 7), hoy), '1 mes');
      expect(edadDe(DateTime(2026, 12, 1), hoy), '0 meses');
      expect(edadDe(DateTime(2027, 1, 1), hoy), isNull);
    });
  });

  late Entorno e;
  late MascotasFalso mascotas;
  late PropietariosFalso propietarios;

  setUp(() {
    e = Entorno();
    mascotas = MascotasFalso();
    propietarios = PropietariosFalso()
      ..resultados = [ResultadoDeBusqueda(propietario: ana(), mascota: luna)];
    e.extra.addAll([
      repositorioDeMascotasProvider.overrideWithValue(mascotas),
      repositorioDePropietariosProvider.overrideWithValue(propietarios),
      repositorioDeExpedienteProvider.overrideWithValue(ExpedienteFalso()),
      repositorioDeAplicacionesProvider.overrideWithValue(
        AplicacionesFalsas({1: 365})
          ..lista = [aplicada(1, 1, DateTime(2026, 6, 1))],
      ),
      repositorioDeVacunasProvider.overrideWithValue(
        VacunasFalsas()
          ..lista = const [
            VacunaDelCatalogo(
              id: 1,
              nombre: 'Triple felina',
              especie: Especie.gato,
              intervaloDias: 365,
            ),
          ],
      ),
    ]);
  });

  Future<void> abrirMascota(WidgetTester tester) async {
    // Alta para que la ficha completa quepa sin desplazarse.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await e.entrarAPacientes(tester);
    await tester.enterText(find.byType(TextField), 'luna');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana Pérez'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luna'));
    await tester.pumpAndSettle();
  }

  Future<void> verDatos(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(Tab, 'Datos'));
    await tester.pumpAndSettle();
  }

  testWidgets('la cabecera muestra retrato, raza, dueño y etiquetas', (
    tester,
  ) async {
    await abrirMascota(tester);

    expect(find.text('Luna'), findsWidgets);
    expect(find.text('Gato · Siamés · de Ana Pérez'), findsOneWidget);
    expect(find.text('4.5 kg'), findsOneWidget);
    expect(find.text('Hembra'), findsOneWidget);
    expect(find.byType(VetcatGato), findsOneWidget);
  });

  testWidgets('el veterinario abre en el historial; Datos tiene el resto', (
    tester,
  ) async {
    await abrirMascota(tester);
    expect(find.text('Historial clínico'), findsOneWidget);

    await verDatos(tester);

    for (final (etiqueta, valor) in [
      ('Especie', 'Gato'),
      ('Raza', 'Siamés'),
      ('Sexo', 'Hembra'),
      ('Nacimiento', '05/03/2022'),
      ('Peso', '4.5 kg'),
      ('Notas', 'Tímida'),
      ('Nombre', 'Ana Pérez'),
      ('Teléfono', '5551234'),
    ]) {
      expect(
        find.widgetWithText(ListTile, etiqueta),
        findsOneWidget,
        reason: etiqueta,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, etiqueta),
          matching: find.text(valor),
        ),
        findsOneWidget,
        reason: valor,
      );
    }
    expect(mascotas.consultas, [9]);
  });

  testWidgets('la pestaña Vacunas tiene la cartilla y el botón de aplicar', (
    tester,
  ) async {
    await abrirMascota(tester);

    await tester.tap(find.widgetWithText(Tab, 'Vacunas'));
    await tester.pumpAndSettle();

    expect(find.text('Triple felina'), findsOneWidget);
    expect(find.text('Aplicada el 01/06/2026'), findsOneWidget);
    expect(find.text('Aplicar vacuna'), findsOneWidget);
  });

  testWidgets('recepción no ve pestañas ni historial', (tester) async {
    e.repositorio.alAbrir[1] = sesionDe(1, roles: const ['recepcionista']);
    e.repositorio.lista = [
      clinica(1, roles: const ['recepcionista']),
    ];
    await abrirMascota(tester);

    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Historial clínico'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Especie'), findsOneWidget);
  });

  testWidgets('lo que no viene no se muestra', (tester) async {
    mascotas.respuesta = luna.copyWith(raza: null, activo: false);

    await abrirMascota(tester);
    expect(find.text('Dada de baja'), findsOneWidget);
    await verDatos(tester);

    expect(find.widgetWithText(ListTile, 'Raza'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Peso'), findsNothing);
  });

  testWidgets('«atrás» regresa a la ficha del propietario', (tester) async {
    await abrirMascota(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Editar'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('el botón de volver hace lo mismo', (tester) async {
    await abrirMascota(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Editar'), findsOneWidget);
  });

  testWidgets('un 403 dice que no hay permiso, sin el texto del backend', (
    tester,
  ) async {
    mascotas.error = errorDeApi(403, 'detalle interno');

    await abrirMascota(tester);

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.text('detalle interno'), findsNothing);
  });

  testWidgets('un 422 muestra el mensaje del backend', (tester) async {
    mascotas.error = errorDeApi(422, 'El peso debe ser mayor que cero');

    await abrirMascota(tester);

    expect(find.text('El peso debe ser mayor que cero'), findsOneWidget);
  });

  testWidgets('otra clínica no conserva la ficha abierta', (tester) async {
    e.repositorio.lista = [clinica(1), clinica(2)];
    await e.entrar(tester);
    await tester.tap(find.text('Clínica 1'));
    await tester.pumpAndSettle();
    await irAPacientes(tester);
    GoRouter.of(tester.element(find.byType(TextField))).go(Rutas.mascota(9));
    await tester.pumpAndSettle();

    await tocarMenu(tester, 'Cambiar de clínica');
    await tester.tap(find.text('Clínica 2'));
    await tester.pumpAndSettle();

    expect(find.text('Gato · Siamés · de Ana Pérez'), findsNothing);
    expect(find.byType(TableroDeHoy), findsOneWidget);
  });

  testWidgets('la vista de cliente no llega a la ficha', (tester) async {
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    await e.entrar(tester);

    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go(Rutas.mascota(9));
    await tester.pumpAndSettle();

    expect(find.text('No tienes permiso'), findsOneWidget);
    expect(mascotas.consultas, isEmpty);
  });
}
