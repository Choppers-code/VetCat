import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/mascotas/repositorio_de_mascotas.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'propietarios_test.dart' show PropietariosFalso, ana, luna;

class AltasFalsas implements RepositorioDeMascotas {
  final registros = <MascotaRequest>[];
  Object? alRegistrar;

  @override
  Future<MascotaResponse> ficha(int id) async => luna;

  @override
  Future<MascotaResponse> editar(int id, MascotaActualizacionRequest datos) =>
      throw UnimplementedError();

  @override
  Future<MascotaResponse> registrar(MascotaRequest datos) async {
    registros.add(datos);
    final error = alRegistrar;
    if (error != null) {
      alRegistrar = null; // solo falla la primera vez
      throw error;
    }
    return MascotaResponse(
      id: 10,
      propietarioId: datos.propietarioId,
      nombre: datos.nombre,
      especie: datos.especie,
      activo: true,
    );
  }
}

void main() {
  late Entorno e;
  late PropietariosFalso propietarios;
  late AltasFalsas altas;

  setUp(() {
    e = Entorno();
    propietarios = PropietariosFalso()
      ..resultados = [ResultadoDeBusqueda(propietario: ana(), mascota: luna)];
    altas = AltasFalsas();
    e.extra.addAll([
      repositorioDePropietariosProvider.overrideWithValue(propietarios),
      repositorioDeMascotasProvider.overrideWithValue(altas),
    ]);
  });

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> abrirFicha(WidgetTester tester) async {
    // Alto para que el formulario entero se construya.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await e.entrarAPacientes(tester);
    await tester.enterText(find.byType(TextField), 'luna');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana Pérez'));
    await tester.pumpAndSettle();
  }

  Future<void> abrirFormulario(WidgetTester tester) async {
    await abrirFicha(tester);
    await tester.tap(find.text('Nueva mascota'));
    await tester.pumpAndSettle();
  }

  Future<void> elegir(
    WidgetTester tester,
    String etiqueta,
    String valor,
  ) async {
    await tester.tap(find.text(etiqueta));
    await tester.pumpAndSettle();
    await tester.tap(find.text(valor).last);
    await tester.pumpAndSettle();
  }

  Future<void> guardar(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  group('contrato (PRO-005)', () {
    test('manda los campos de MascotaRequest y omite los vacíos', () {
      final completa = MascotaRequest(
        propietarioId: 5,
        nombre: 'Max',
        especie: Especie.perro,
        raza: 'Labrador',
        sexo: Sexo.macho,
        fechaNacimiento: DateTime(2024, 3, 7),
        pesoKg: 12.5,
        notas: 'Muerde',
      );
      expect(completa.toJson(), {
        'propietarioId': 5,
        'nombre': 'Max',
        'especie': 'PERRO',
        'raza': 'Labrador',
        'sexo': 'MACHO',
        'fechaNacimiento': '2024-03-07',
        'pesoKg': 12.5,
        'notas': 'Muerde',
      });

      const minima = MascotaRequest(
        propietarioId: 5,
        nombre: 'Kiwi',
        especie: Especie.ave,
      );
      expect(minima.toJson(), {
        'propietarioId': 5,
        'nombre': 'Kiwi',
        'especie': 'AVE',
      });
    });

    test('cada especie y sexo se manda con su valor del contrato', () {
      expect(
        [
          for (final v in Especie.values)
            MascotaRequest(
              propietarioId: 1,
              nombre: 'x',
              especie: v,
            ).toJson()['especie'],
        ],
        ['PERRO', 'GATO', 'AVE', 'ROEDOR', 'REPTIL', 'OTRA'],
      );
      expect(
        [
          for (final s in Sexo.values)
            MascotaRequest(
              propietarioId: 1,
              nombre: 'x',
              especie: Especie.otra,
              sexo: s,
            ).toJson()['sexo'],
        ],
        ['MACHO', 'HEMBRA', 'DESCONOCIDO'],
      );
    });
  });

  group('alta desde la ficha del propietario', () {
    testWidgets('el botón abre el formulario y atrás vuelve a la ficha', (
      tester,
    ) async {
      await abrirFormulario(tester);
      expect(find.text('Nueva mascota de Ana Pérez'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Teléfono: 5551234'), findsOneWidget);
      expect(altas.registros, isEmpty);
    });

    testWidgets('un propietario dado de baja no ofrece el alta', (
      tester,
    ) async {
      propietarios.ficha0 = ana(mascotas: [luna]).copyWith(activo: false);
      await abrirFicha(tester);

      expect(find.text('Dado de baja'), findsOneWidget);
      expect(find.text('Nueva mascota'), findsNothing);
    });

    testWidgets(
      'guarda con el propietario y vuelve a la ficha con la mascota',
      (tester) async {
        await abrirFormulario(tester);
        await tester.enterText(campo('Nombre'), '  Max ');
        await elegir(tester, 'Especie', 'Perro');
        await tester.enterText(campo('Raza (opcional)'), 'Labrador');
        await elegir(tester, 'Sexo (opcional)', 'Macho');
        await tester.enterText(campo('Peso en kg (opcional)'), '12,5');
        propietarios.ficha0 = ana(
          mascotas: [
            luna,
            const MascotaResponse(
              id: 10,
              propietarioId: 5,
              nombre: 'Max',
              especie: Especie.perro,
              activo: true,
            ),
          ],
        );

        await guardar(tester);

        final enviada = altas.registros.single;
        expect(enviada.propietarioId, 5);
        expect(enviada.nombre, 'Max');
        expect(enviada.especie, Especie.perro);
        expect(enviada.raza, 'Labrador');
        expect(enviada.sexo, Sexo.macho);
        expect(enviada.pesoKg, 12.5);
        expect(enviada.notas, isNull);
        expect(enviada.fechaNacimiento, isNull);
        expect(find.text('Teléfono: 5551234'), findsOneWidget);
        expect(find.text('Max'), findsOneWidget);
        expect(find.text('Max registrada'), findsOneWidget);
      },
    );

    testWidgets('sin nombre o sin especie no llama al backend', (tester) async {
      await abrirFormulario(tester);

      await guardar(tester);

      expect(find.text('Obligatorio'), findsNWidgets(2));
      expect(altas.registros, isEmpty);
    });

    for (final peso in ['0', '-3', 'mucho', '10000']) {
      testWidgets('un peso "$peso" no se manda', (tester) async {
        await abrirFormulario(tester);
        await tester.enterText(campo('Nombre'), 'Max');
        await elegir(tester, 'Especie', 'Perro');
        await tester.enterText(campo('Peso en kg (opcional)'), peso);

        await guardar(tester);

        expect(find.text('Peso no válido'), findsOneWidget);
        expect(altas.registros, isEmpty);
      });
    }

    testWidgets('un 422 muestra el mensaje del backend y conserva lo escrito', (
      tester,
    ) async {
      altas.alRegistrar = errorDeApi(422, 'La fecha no puede ser futura');
      await abrirFormulario(tester);
      await tester.enterText(campo('Nombre'), 'Max');
      await elegir(tester, 'Especie', 'Perro');

      await guardar(tester);

      expect(find.text('La fecha no puede ser futura'), findsOneWidget);
      expect(find.text('Max'), findsOneWidget);
    });

    for (final estado in [403, 404, 500]) {
      testWidgets('un $estado muestra texto fijo, no el del backend', (
        tester,
      ) async {
        altas.alRegistrar = errorDeApi(estado, 'detalle interno');
        await abrirFormulario(tester);
        await tester.enterText(campo('Nombre'), 'Max');
        await elegir(tester, 'Especie', 'Perro');

        await guardar(tester);

        expect(find.text('detalle interno'), findsNothing);
        expect(
          find.text(
            ErrorDeApi.mensajePorTipo(ErrorDeApi.tipoPorEstado(estado)),
          ),
          findsOneWidget,
        );
      });
    }
  });
}
