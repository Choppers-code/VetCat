import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/veterinario/tablero_de_hoy.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/mascotas/repositorio_de_mascotas.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';
import 'propietarios_test.dart' show PropietariosFalso, ana, luna;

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

  @override
  Future<MascotaResponse> registrar(MascotaRequest datos) =>
      throw UnimplementedError();
}

void main() {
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
    ]);
  });

  Future<void> abrirMascota(WidgetTester tester) async {
    await e.entrarAPacientes(tester);
    await tester.enterText(find.byType(TextField), 'luna');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana Pérez'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luna'));
    await tester.pumpAndSettle();
  }

  testWidgets('muestra los datos generales y el propietario', (tester) async {
    await abrirMascota(tester);

    for (final texto in [
      'Especie: Gato',
      'Raza: Siamés',
      'Sexo: Hembra',
      'Nacimiento: 05/03/2022',
      'Peso: 4.5 kg',
      'Notas: Tímida',
      'Ana Pérez',
      'Teléfono: 5551234',
    ]) {
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
    expect(mascotas.consultas, [9]);
  });

  testWidgets('lo que no viene no se muestra', (tester) async {
    mascotas.respuesta = luna.copyWith(raza: null, activo: false);

    await abrirMascota(tester);

    expect(find.text('Dada de baja'), findsOneWidget);
    expect(find.textContaining('Raza:'), findsNothing);
    expect(find.textContaining('Peso:'), findsNothing);
  });

  testWidgets('«atrás» regresa a la ficha del propietario', (tester) async {
    await abrirMascota(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Especie: Gato'), findsNothing);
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

    expect(find.text('Especie: Gato'), findsNothing);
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
