import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/permisos.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';

import 'apoyo.dart';
import 'propietarios_apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
  }

  group('búsqueda (PRO-002)', () {
    testWidgets('pide al menos tres letras antes de buscar', (tester) async {
      final p = await abrirPropietarios(tester, e);

      expect(find.text('Escribe al menos 3 letras y busca.'), findsOneWidget);
      await buscar(tester, 'an');

      expect(p.busquedas, isEmpty);
      expect(find.text('Escribe al menos 3 letras y busca.'), findsOneWidget);
    });

    testWidgets('encuentra por propietario y por mascota', (tester) async {
      final p = await abrirPropietarios(tester, e);

      await buscar(tester, 'firu');

      expect(p.busquedas, [(1, 'firu')]);
      expect(find.text('Ana Torres'), findsOneWidget);
      expect(find.text('5550001 · Mascota: Firulais (Perro)'), findsOneWidget);
    });

    testWidgets('sin resultados lo dice', (tester) async {
      await abrirPropietarios(tester, e);

      await buscar(tester, 'Zacarías');

      expect(find.textContaining('Sin resultados.'), findsOneWidget);
    });

    testWidgets('si falla ofrece reintentar sin el mensaje crudo', (
      tester,
    ) async {
      final p = await abrirPropietarios(tester, e);
      p.errorAlBuscar = errorDeApi(500, 'NullPointerException');

      await buscar(tester, 'Ana');

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.textContaining('NullPointer'), findsNothing);
      p.errorAlBuscar = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Torres'), findsOneWidget);
    });
  });

  group('ficha', () {
    testWidgets('muestra datos y mascotas y vuelve con la búsqueda', (
      tester,
    ) async {
      await abrirPropietarios(tester, e);
      await buscar(tester, 'Ana');

      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      expect(find.text('ACTIVO'), findsOneWidget);
      expect(find.text('Teléfono: 5550001'), findsOneWidget);
      expect(find.text('Correo: ana@correo.mx'), findsOneWidget);
      expect(find.textContaining('Dirección'), findsNothing);
      expect(find.text('Firulais'), findsOneWidget);
      expect(find.text('Perro · Criollo'), findsOneWidget);

      await tester.tap(find.text('Propietarios').last);
      await tester.pumpAndSettle();
      expect(find.text('Ana Torres'), findsOneWidget);
    });

    testWidgets('el menú marca Propietarios en la ficha', (tester) async {
      await abrirPropietarios(tester, e);
      await buscar(tester, 'Ana');

      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      final menu = tester.widget<NavigationRail>(find.byType(NavigationRail));
      final marcado = menu.destinations[menu.selectedIndex!].label as Text;
      expect(marcado.data, 'Propietarios');
    });

    testWidgets('uno dado de baja no se edita', (tester) async {
      final p = await abrirPropietarios(tester, e);
      p.porClinica[1]![1] = propietario(1, 'Ana Torres', activo: false);
      // Solo se encuentra incluyendo lo dado de baja.
      await tester.tap(find.text('Incluir dados de baja'));
      await buscar(tester, 'Ana');

      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      expect(find.text('DADO DE BAJA'), findsOneWidget);
      expect(find.text('Editar datos'), findsNothing);
      expect(find.text('Sin mascotas activas.'), findsOneWidget);
    });

    testWidgets('si no se puede leer ofrece reintentar', (tester) async {
      final p = await abrirPropietarios(tester, e);
      await buscar(tester, 'Ana');
      p.errorAlLeer = errorDeApi(503, 'caído');

      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('caído'), findsNothing);
    });
  });

  group('alta y edición (PRO-001, PRO-009)', () {
    testWidgets('registra y abre la ficha nueva', (tester) async {
      final p = await abrirPropietarios(tester, e);

      await tester.tap(find.text('Nuevo propietario'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), ' Carla Ruiz ');
      await tester.enterText(campo('Teléfono'), '5559876');
      await guardar(tester);

      final (id, datos) = p.guardados.single;
      expect(id, isNull);
      expect(datos.toJson(), {
        'nombre': 'Carla Ruiz',
        'telefono': '5559876',
        'confirmarDuplicado': false,
      });
      expect(find.text('Carla Ruiz registrado.'), findsOneWidget);
      expect(find.text('Teléfono: 5559876'), findsOneWidget);
      expect(find.text('Correo: sin correo'), findsOneWidget);
    });

    testWidgets('valida en el cliente sin llamar al backend', (tester) async {
      final p = await abrirPropietarios(tester, e);
      await tester.tap(find.text('Nuevo propietario'));
      await tester.pumpAndSettle();

      await tester.enterText(campo('Teléfono'), 'sin número');
      await tester.enterText(campo('Correo (opcional)'), 'ana@');
      await guardar(tester);

      expect(find.text('Obligatorio'), findsOneWidget);
      expect(find.text('Escribe al menos un número'), findsOneWidget);
      expect(find.text('Correo no válido'), findsOneWidget);
      expect(p.guardados, isEmpty);
    });

    testWidgets('un teléfono repetido se confirma y se guarda', (tester) async {
      final p = await abrirPropietarios(tester, e);
      p.erroresAlGuardar.add(
        errorDeApi(409, 'Ya hay un propietario con ese teléfono'),
      );
      await tester.tap(find.text('Nuevo propietario'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Carla Ruiz');
      await tester.enterText(campo('Teléfono'), '5550001');
      await guardar(tester);

      expect(
        find.text('Ya hay un propietario con ese teléfono'),
        findsOneWidget,
      );
      await tester.tap(find.text('Registrar de todos modos'));
      await tester.pumpAndSettle();

      expect(p.guardados.map((g) => g.$2.confirmarDuplicado), [false, true]);
      expect(find.text('Carla Ruiz registrado.'), findsOneWidget);
    });

    testWidgets('revisar el duplicado deja el formulario como estaba', (
      tester,
    ) async {
      final p = await abrirPropietarios(tester, e);
      p.erroresAlGuardar.add(errorDeApi(409, 'Teléfono repetido'));
      await tester.tap(find.text('Nuevo propietario'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Carla Ruiz');
      await tester.enterText(campo('Teléfono'), '5550001');
      await guardar(tester);

      await tester.tap(find.text('Revisar'));
      await tester.pumpAndSettle();

      expect(p.guardados, hasLength(1));
      expect(find.text('Carla Ruiz'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('edita y un 422 se muestra sin cerrar', (tester) async {
      final p = await abrirPropietarios(tester, e);
      await buscar(tester, 'Ana');
      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();
      p.erroresAlGuardar.add(errorDeApi(422, 'El correo no es válido'));

      await tester.tap(find.text('Editar datos'));
      await tester.pumpAndSettle();
      expect(find.text('ana@correo.mx'), findsOneWidget);
      await tester.enterText(campo('Teléfono'), '5552222');
      await guardar(tester);
      expect(find.text('El correo no es válido'), findsOneWidget);

      await guardar(tester);

      expect(p.guardados.map((g) => g.$1), [1, 1]);
      expect(p.guardados.last.$2.correo, 'ana@correo.mx');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Datos de Ana Torres guardados.'), findsOneWidget);
      expect(find.text('Teléfono: 5552222'), findsOneWidget);
    });

    testWidgets('la dirección solo con visitas a domicilio', (tester) async {
      final p = await abrirPropietarios(
        tester,
        e,
        funciones: const ['visitas_domicilio'],
      );
      await tester.tap(find.text('Nuevo propietario'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Carla Ruiz');
      await tester.enterText(campo('Teléfono'), '5559876');
      await tester.enterText(campo('Dirección (opcional)'), 'Calle 1');
      await guardar(tester);

      expect(p.guardados.single.$2.direccion, 'Calle 1');
      expect(find.text('Dirección: Calle 1'), findsOneWidget);
    });

    testWidgets('editar puede borrar la dirección', (tester) async {
      final p = await abrirPropietarios(
        tester,
        e,
        funciones: const ['visitas_domicilio'],
      );
      p.porClinica[1]![1] = propietario(
        1,
        'Ana Torres',
        correo: 'ana@correo.mx',
        direccion: 'Calle 1',
        mascotas: [mascota(10, 1, 'Firulais', raza: 'Criollo')],
      );
      await buscar(tester, 'Ana');
      await tester.tap(find.text('Ana Torres'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Editar datos'));
      await tester.pumpAndSettle();
      expect(find.text('Calle 1'), findsOneWidget);

      await tester.enterText(campo('Dirección (opcional)'), '');
      await guardar(tester);

      expect(p.guardados.last.$2.direccion, '');
      expect(find.text('Datos de Ana Torres guardados.'), findsOneWidget);
    });
  });

  group('roles', () {
    testWidgets('recepción entra a Propietarios', (tester) async {
      await abrirPropietarios(tester, e, roles: const ['recepcionista']);

      expect(find.text('Nuevo propietario'), findsOneWidget);
    });

    testWidgets('el veterinario entra a Propietarios', (tester) async {
      await abrirPropietarios(tester, e, roles: const ['veterinario']);

      expect(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Propietarios'),
        ),
        findsOneWidget,
      );
      expect(find.text('Nuevo propietario'), findsOneWidget);
      expect(find.text('Incluir dados de baja'), findsNothing);
    });

    test('la guarda manda a sin permiso a quien no atiende propietarios', () {
      ConSesion con(List<String> roles) => ConSesion(
        identidad: SesionFalsa(rolesDePrueba: const {}),
        clinicas: [clinica(1, roles: roles)],
        clinica: sesionDe(1, roles: roles),
      );
      final ficha = Uri.parse(Rutas.propietario(5));

      expect(redirigir(con(['veterinario']), ficha), isNull);
      expect(redirigir(con(['cliente']), ficha), Rutas.sinPermiso);
      expect(redirigir(con(['recepcionista']), ficha), isNull);
      expect(redirigir(con(['clinica_admin']), ficha), isNull);
    });
  });

  group('aislamiento entre clínicas', () {
    testWidgets('al cambiar de clínica no quedan datos de la anterior', (
      tester,
    ) async {
      final p = await abrirPropietarios(tester, e, clinicas: const [1, 2]);
      await buscar(tester, 'Ana');
      expect(find.text('Ana Torres'), findsOneWidget);

      await tester.tap(find.text('Cambiar de clínica'));
      await tester.pumpAndSettle();
      await entrarEnClinica(tester, 1);
      await irAPropietarios(tester);

      expect(find.text('Ana Torres'), findsNothing);
      expect(find.text('Escribe al menos 3 letras y busca.'), findsOneWidget);
      await buscar(tester, 'Ana');
      expect(find.textContaining('Sin resultados.'), findsOneWidget);
      expect(p.busquedas, [(1, 'Ana'), (2, 'Ana')]);
    });

    testWidgets('la ficha de otra clínica no se muestra', (tester) async {
      await abrirPropietarios(tester, e, clinicas: const [1, 2]);
      await tester.tap(find.text('Cambiar de clínica'));
      await tester.pumpAndSettle();
      await entrarEnClinica(tester, 1);

      await abrirRuta(tester, Rutas.propietario(1));

      expect(find.text('No se encontró lo que buscas.'), findsOneWidget);
      expect(find.text('Ana Torres'), findsNothing);
    });
  });
}
