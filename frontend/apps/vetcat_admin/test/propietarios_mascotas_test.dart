import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'propietarios_apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<RepositorioDePropietariosFalso> abrirFicha(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
  }) async {
    final p = await abrirPropietarios(tester, e, roles: roles);
    await buscar(tester, 'Ana');
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();
    return p;
  }

  Future<void> elegir<T>(
    WidgetTester tester,
    String etiqueta,
    String opcion,
  ) async {
    await tester.tap(find.widgetWithText(DropdownButtonFormField<T>, etiqueta));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
  }

  group('alta (PRO-005)', () {
    testWidgets('registra y aparece en la ficha', (tester) async {
      final p = await abrirFicha(tester);

      await tester.tap(find.text('Nueva mascota'));
      await tester.pumpAndSettle();
      expect(find.text('Nueva mascota de Ana Torres'), findsOneWidget);
      await tester.enterText(campo('Nombre'), ' Michi ');
      await elegir<Especie>(tester, 'Especie', 'Gato');
      await elegir<Sexo>(tester, 'Sexo (opcional)', 'Hembra');
      await tester.enterText(campo('Peso en kg (opcional)'), '4,25');
      await guardar(tester);

      final (accion, id, cuerpo) = p.mascotas.guardadas.single;
      expect((accion, id), ('alta', 1));
      expect(cuerpo, {
        'nombre': 'Michi',
        'especie': 'GATO',
        'sexo': 'HEMBRA',
        'pesoKg': 4.25,
      });
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Michi registrada.'), findsOneWidget);
      expect(find.text('Gato · Hembra · 4.25 kg'), findsOneWidget);
    });

    testWidgets('la fecha escrita va como AAAA-MM-DD', (tester) async {
      final p = await abrirFicha(tester);
      await tester.tap(find.text('Nueva mascota'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Michi');
      await elegir<Especie>(tester, 'Especie', 'Gato');

      await tester.enterText(campo('Nacimiento (opcional)'), '2024-02-29');
      await guardar(tester);

      expect(p.mascotas.guardadas.single.$3['fechaNacimiento'], '2024-02-29');
      expect(find.textContaining('nació el 29/02/2024'), findsOneWidget);
    });

    for (final (fecha, error) in [
      ('2023-02-29', 'Escribe la fecha como AAAA-MM-DD'),
      ('29/02/2024', 'Escribe la fecha como AAAA-MM-DD'),
      ('2999-01-01', 'No puede ser futura'),
    ]) {
      testWidgets('rechaza la fecha $fecha', (tester) async {
        final p = await abrirFicha(tester);
        await tester.tap(find.text('Nueva mascota'));
        await tester.pumpAndSettle();
        await tester.enterText(campo('Nombre'), 'Michi');
        await elegir<Especie>(tester, 'Especie', 'Gato');

        await tester.enterText(campo('Nacimiento (opcional)'), fecha);
        await guardar(tester);

        expect(find.text(error), findsOneWidget);
        expect(p.mascotas.guardadas, isEmpty);
      });
    }

    testWidgets('valida nombre, especie y peso sin llamar al backend', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      await tester.tap(find.text('Nueva mascota'));
      await tester.pumpAndSettle();

      await tester.enterText(campo('Peso en kg (opcional)'), '4.555');
      await guardar(tester);

      expect(find.text('Obligatorio'), findsNWidgets(2));
      expect(find.text('Peso no válido'), findsOneWidget);
      expect(p.mascotas.guardadas, isEmpty);
    });

    testWidgets('un 422 se muestra sin cerrar', (tester) async {
      final p = await abrirFicha(tester);
      p.mascotas.errores.add(
        errorDeApi(422, 'La fecha de nacimiento no puede ser futura'),
      );
      await tester.tap(find.text('Nueva mascota'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Michi');
      await elegir<Especie>(tester, 'Especie', 'Gato');

      await guardar(tester);

      expect(
        find.text('La fecha de nacimiento no puede ser futura'),
        findsOneWidget,
      );
      expect(find.text('Michi'), findsOneWidget);
    });

    testWidgets('un error del servidor no muestra el mensaje crudo', (
      tester,
    ) async {
      final p = await abrirFicha(tester);
      p.mascotas.errores.add(errorDeApi(500, 'SQLException'));
      await tester.tap(find.text('Nueva mascota'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Michi');
      await elegir<Especie>(tester, 'Especie', 'Gato');

      await guardar(tester);

      expect(find.textContaining('SQLException'), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('edición (PRO-006, PRO-008)', () {
    testWidgets('abre con los datos y guarda sin el propietario', (
      tester,
    ) async {
      final p = await abrirPropietarios(tester, e);
      p.porClinica[1]![1] = propietario(
        1,
        'Ana Torres',
        mascotas: [
          mascota(
            10,
            1,
            'Firulais',
            raza: 'Criollo',
            sexo: Sexo.macho,
            fechaNacimiento: DateTime(2020, 5, 3),
            pesoKg: 12.5,
            notas: 'Muerde',
          ),
        ],
      );
      await buscar(tester, 'Ana');
      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('Editar mascota'), findsOneWidget);
      expect(find.text('2020-05-03'), findsOneWidget);
      expect(find.text('Muerde'), findsOneWidget);
      await tester.enterText(campo('Peso en kg (opcional)'), '13');
      await tester.enterText(campo('Notas (opcional)'), '');
      await guardar(tester);

      final (accion, id, cuerpo) = p.mascotas.guardadas.single;
      expect((accion, id), ('editar', 10));
      expect(cuerpo, {
        'nombre': 'Firulais',
        'especie': 'PERRO',
        'raza': 'Criollo',
        'sexo': 'MACHO',
        'fechaNacimiento': '2020-05-03',
        'pesoKg': 13,
      });
      expect(cuerpo.containsKey('propietarioId'), isFalse);
      expect(find.text('Datos de Firulais guardados.'), findsOneWidget);
      expect(
        find.text('Perro · Criollo · Macho · nació el 03/05/2020 · 13 kg'),
        findsOneWidget,
      );
    });

    testWidgets('borrar la fecha deja de mandarla', (tester) async {
      final p = await abrirPropietarios(tester, e);
      p.porClinica[1]![1] = propietario(
        1,
        'Ana Torres',
        mascotas: [mascota(10, 1, 'Firulais', fechaNacimiento: DateTime(2020))],
      );
      await buscar(tester, 'Ana');
      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();

      await tester.enterText(campo('Nacimiento (opcional)'), ' ');
      await guardar(tester);

      expect(
        p.mascotas.guardadas.single.$3.containsKey('fechaNacimiento'),
        isFalse,
      );
    });

    testWidgets('cancelar no guarda', (tester) async {
      final p = await abrirFicha(tester);
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(p.mascotas.guardadas, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  testWidgets('recepción también registra mascotas', (tester) async {
    final p = await abrirFicha(tester, roles: const ['recepcionista']);
    await tester.tap(find.text('Nueva mascota'));
    await tester.pumpAndSettle();
    await tester.enterText(campo('Nombre'), 'Michi');
    await elegir<Especie>(tester, 'Especie', 'Gato');

    await guardar(tester);

    expect(p.mascotas.guardadas, hasLength(1));
  });

  testWidgets('un propietario dado de baja no ofrece mascotas nuevas', (
    tester,
  ) async {
    final p = await abrirPropietarios(tester, e);
    p.porClinica[1]![1] = propietario(
      1,
      'Ana Torres',
      activo: false,
      mascotas: [mascota(10, 1, 'Firulais')],
    );
    // Solo se encuentra incluyendo lo dado de baja.
    await tester.tap(find.text('Incluir dados de baja'));
    await buscar(tester, 'Ana');
    await tester.tap(find.text('Ana Torres'));
    await tester.pumpAndSettle();

    expect(find.text('Nueva mascota'), findsNothing);
    expect(find.text('Editar'), findsNothing);
  });
}
