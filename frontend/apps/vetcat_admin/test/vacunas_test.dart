import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_inventario.dart';
import 'package:vetcat_admin/datos/repositorio_de_expediente.dart';
import 'package:vetcat_admin/datos/repositorio_de_vacunas.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/permisos.dart';
import 'package:vetcat_admin/navegacion/router.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

VacunaDelCatalogo vacuna(
  int id,
  String nombre, {
  Especie especie = Especie.perro,
  int intervaloDias = 365,
  bool activo = true,
  int? conceptoId,
}) => VacunaDelCatalogo(
  id: id,
  nombre: nombre,
  especie: especie,
  intervaloDias: intervaloDias,
  activo: activo,
  conceptoId: conceptoId,
);

AlertaDeVacuna alerta(
  String mascota,
  String vacuna, {
  int dias = -3,
  String proxima = '2026-12-05',
}) => AlertaDeVacuna(
  mascotaId: 1,
  propietarioId: 1,
  mascotaNombre: mascota,
  propietarioNombre: 'Ana Torres',
  vacunaNombre: vacuna,
  proximaDosis: proxima,
  diasRestantes: dias,
  estado: dias < 0 ? EstadoDeAlerta.vencida : EstadoDeAlerta.proxima,
);

/// Catálogo y alertas por clínica: cada llamada va a la clínica de la última
/// sesión abierta, como el esquema de cada una.
class RepositorioDeVacunasFalso implements RepositorioDeVacunas {
  RepositorioDeVacunasFalso(this._clinicaActiva);

  final int Function() _clinicaActiva;

  final Map<int, List<VacunaDelCatalogo>> catalogos = {
    1: [
      vacuna(1, 'Antirrábica', conceptoId: 7),
      vacuna(2, 'Triple felina', especie: Especie.gato, activo: false),
    ],
    2: [vacuna(3, 'Séxtuple canina')],
  };
  final Map<int, List<AlertaDeVacuna>> alertasPorClinica = {
    1: [
      alerta('Rocky', 'Antirrábica'),
      alerta('Luna', 'Triple felina', dias: 0, proxima: '2026-12-08'),
      alerta('Kiwi', 'Antirrábica', dias: 1, proxima: '2026-12-09'),
    ],
  };
  final List<(int?, Map<String, Object?>)> guardadas = [];
  final List<int> catalogosPedidos = [];
  final List<Object> errores = [];
  Object? errorAlListar;
  Object? errorEnAlertas;
  int conceptosPedidos = 0;
  int _siguiente = 50;

  List<VacunaDelCatalogo> get _catalogo =>
      catalogos.putIfAbsent(_clinicaActiva(), () => []);

  @override
  Future<List<VacunaDelCatalogo>> catalogo() async {
    catalogosPedidos.add(_clinicaActiva());
    if (errorAlListar != null) throw errorAlListar!;
    return List.of(_catalogo);
  }

  VacunaDelCatalogo _guardar(int? id, VacunaCatalogoRequest datos) {
    guardadas.add((id, datos.aJson()));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    final guardada = vacuna(
      id ?? _siguiente++,
      datos.nombre,
      especie: datos.especie,
      intervaloDias: datos.intervaloDias,
      activo: datos.activo,
      conceptoId: datos.conceptoId,
    );
    final lista = _catalogo;
    final posicion = lista.indexWhere((v) => v.id == guardada.id);
    if (posicion < 0) {
      lista.add(guardada);
    } else {
      lista[posicion] = guardada;
    }
    return guardada;
  }

  @override
  Future<VacunaDelCatalogo> crear(VacunaCatalogoRequest datos) async =>
      _guardar(null, datos);

  @override
  Future<VacunaDelCatalogo> editar(int id, VacunaCatalogoRequest datos) async =>
      _guardar(id, datos);

  @override
  Future<List<AlertaDeVacuna>> alertas() async {
    if (errorEnAlertas != null) throw errorEnAlertas!;
    return alertasPorClinica[_clinicaActiva()] ?? const [];
  }

  @override
  Future<List<ConceptoDeCaja>> conceptos() async {
    conceptosPedidos++;
    return const [
      ConceptoDeCaja(
        id: 7,
        nombre: 'Vacuna antirrábica',
        tipo: 'SERVICIO',
        activo: true,
      ),
      ConceptoDeCaja(
        id: 8,
        nombre: 'Vacuna triple',
        tipo: 'SERVICIO',
        activo: true,
      ),
    ];
  }
}

void main() {
  late Entorno e;
  late RepositorioDeVacunasFalso v;
  setUp(() {
    e = Entorno();
    v = RepositorioDeVacunasFalso(() => e.sesiones.aperturas.last);
  });

  Finder enMenu(String texto) => find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text(texto),
  );

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
    List<String> funciones = const ['ventas'],
    List<int> clinicas = const [1],
  }) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: const {});
    e.sesiones.lista = [for (final id in clinicas) clinica(id, roles: roles)];
    for (final id in clinicas) {
      e.sesiones.alAbrir[id] = sesionDe(id, roles: roles, funciones: funciones);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...e.overrides,
          repositorioDeVacunasProvider.overrideWithValue(v),
        ],
        child: const VetcatAdmin(),
      ),
    );
    await tester.pumpAndSettle();
    if (clinicas.length > 1) {
      await tester.tap(enMenu('Clínicas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar').first);
      await tester.pumpAndSettle();
    }
    if (enMenu('Vacunas').evaluate().isEmpty) return;
    await tester.tap(enMenu('Vacunas'));
    await tester.pumpAndSettle();
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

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

  group('catálogo (VAC-001)', () {
    testWidgets('lista especie, intervalo, estado y concepto', (tester) async {
      await abrir(tester);

      expect(find.text('Antirrábica'), findsOneWidget);
      expect(
        find.text('Perro · cada 365 días · se cobra como Vacuna antirrábica'),
        findsOneWidget,
      );
      expect(find.text('ACTIVA'), findsOneWidget);
      expect(find.text('INACTIVA'), findsOneWidget);
      expect(find.text('Activar'), findsOneWidget);
    });

    testWidgets('vacío lo dice', (tester) async {
      v.catalogos[1] = [];

      await abrir(tester);

      expect(find.textContaining('El catálogo está vacío'), findsOneWidget);
    });

    testWidgets('si falla ofrece reintentar sin el mensaje crudo', (
      tester,
    ) async {
      v.errorAlListar = errorDeApi(500, 'PSQLException');

      await abrir(tester);

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.textContaining('PSQL'), findsNothing);
      v.errorAlListar = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Antirrábica'), findsOneWidget);
    });

    testWidgets('agrega una vacuna', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();

      await tester.enterText(campo('Nombre'), ' Parvovirus ');
      await elegir<Especie>(tester, 'Especie', 'Perro');
      await tester.enterText(campo('Intervalo en días'), '21');
      await elegir<int?>(
        tester,
        'Concepto de caja (opcional)',
        'Vacuna triple',
      );
      await guardar(tester);

      final (id, cuerpo) = v.guardadas.single;
      expect(id, null);
      expect(cuerpo, {
        'nombre': 'Parvovirus',
        'especie': 'PERRO',
        'intervaloDias': 21,
        'activo': true,
        'conceptoId': 8,
      });
      expect(find.text('Parvovirus agregada al catálogo.'), findsOneWidget);
      expect(find.text('Parvovirus'), findsOneWidget);
    });

    testWidgets('valida sin llamar al backend', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();

      await tester.enterText(campo('Intervalo en días'), '0');
      await guardar(tester);

      expect(find.text('Obligatorio'), findsNWidgets(2));
      expect(find.text('Escribe un entero mayor que cero'), findsOneWidget);
      expect(v.guardadas, isEmpty);
    });

    testWidgets('un 409 por nombre repetido se muestra y deja corregir', (
      tester,
    ) async {
      v.errores.add(
        errorDeApi(409, 'Ya existe una vacuna con ese nombre para esa especie'),
      );
      await abrir(tester);
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Antirrábica');
      await elegir<Especie>(tester, 'Especie', 'Perro');
      await tester.enterText(campo('Intervalo en días'), '365');

      await guardar(tester);

      expect(
        find.text('Ya existe una vacuna con ese nombre para esa especie'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsOneWidget);

      // Con otro nombre ya se guarda.
      await tester.enterText(campo('Nombre'), 'Antirrábica anual');
      await guardar(tester);

      expect(v.guardadas.last.$2['nombre'], 'Antirrábica anual');
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('un 422 del backend se muestra en el diálogo', (tester) async {
      v.errores.add(errorDeApi(422, 'El concepto no existe en la clínica'));
      await abrir(tester);
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();
      await tester.enterText(campo('Nombre'), 'Antirrábica');
      await elegir<Especie>(tester, 'Especie', 'Perro');
      await tester.enterText(campo('Intervalo en días'), '365');

      await guardar(tester);

      expect(find.text('El concepto no existe en la clínica'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('editar conserva el concepto y el estado', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Editar').first);
      await tester.pumpAndSettle();

      await tester.enterText(campo('Intervalo en días'), '180');
      await guardar(tester);

      final (id, cuerpo) = v.guardadas.single;
      expect(id, 1);
      expect(cuerpo['intervaloDias'], 180);
      expect(cuerpo['conceptoId'], 7);
      expect(cuerpo['activo'], true);
      expect(find.text('Datos de Antirrábica guardados.'), findsOneWidget);
    });

    testWidgets('desactivar manda el resto igual', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Desactivar'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('no se puede volver a activar'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Desactivar'));
      await tester.pumpAndSettle();

      final (id, cuerpo) = v.guardadas.single;
      expect(id, 1);
      expect(cuerpo, {
        'nombre': 'Antirrábica',
        'especie': 'PERRO',
        'intervaloDias': 365,
        'activo': false,
        'conceptoId': 7,
      });
      expect(find.text('Antirrábica desactivada.'), findsOneWidget);
      expect(find.text('INACTIVA'), findsNWidgets(2));
    });

    testWidgets('cancelar no desactiva', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Desactivar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(v.guardadas, isEmpty);
      expect(find.text('ACTIVA'), findsOneWidget);
    });

    testWidgets('activar una inactiva no pide confirmación', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Activar'));
      await tester.pumpAndSettle();

      expect(v.guardadas.single.$1, 2);
      expect(v.guardadas.single.$2['activo'], true);
      expect(find.text('Triple felina activada.'), findsOneWidget);
    });

    testWidgets('sin ventas no ofrece concepto ni lo pide', (tester) async {
      v.catalogos[1] = [vacuna(1, 'Antirrábica')];
      await abrir(tester, funciones: const []);
      await tester.tap(find.text('Nueva vacuna'));
      await tester.pumpAndSettle();

      expect(find.text('Concepto de caja (opcional)'), findsNothing);
      expect(v.conceptosPedidos, 0);
    });
  });

  test('lee la respuesta de recepción, sin id ni intervalo', () {
    final vacuna = VacunaDelCatalogo.desdeJson({
      'nombre': 'Antirrábica',
      'especie': 'PERRO',
      'existencia': 4,
    });

    expect(vacuna.id, isNull);
    expect(vacuna.intervaloDias, isNull);
    expect(vacuna.activo, isTrue);
    expect(vacuna.especie, Especie.perro);
  });

  group('alertas (VAC-007)', () {
    Future<void> abrirAlertas(WidgetTester tester) async {
      await abrir(tester);
      await tester.tap(find.text('Alertas'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra vencidas y próximas con sus días', (tester) async {
      await abrirAlertas(tester);

      expect(find.text('Vencidas (1)'), findsOneWidget);
      expect(find.text('Próximas (2)'), findsOneWidget);
      // Cada alerta queda bajo su sección.
      final vencidas = tester.getTopLeft(find.text('Vencidas (1)')).dy;
      final proximas = tester.getTopLeft(find.text('Próximas (2)')).dy;
      final rocky = tester.getTopLeft(find.text('Rocky · Antirrábica')).dy;
      expect(rocky, inInclusiveRange(vencidas, proximas));
      expect(find.text('Rocky · Antirrábica'), findsOneWidget);
      expect(
        find.text(
          'Propietario: Ana Torres · próxima dosis 05/12/2026 (hace 3 días)',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('(hoy)'), findsOneWidget);
      expect(find.textContaining('(en 1 día)'), findsOneWidget);
      expect(find.text('VENCIDA'), findsOneWidget);
      expect(find.text('PRÓXIMA'), findsNWidgets(2));
    });

    testWidgets('tocar una alerta abre la ficha del propietario', (
      tester,
    ) async {
      await abrirAlertas(tester);

      await tester.tap(find.text('Rocky · Antirrábica'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final contenedor = ProviderScope.containerOf(
        tester.element(find.byType(VetcatAdmin)),
        listen: false,
      );
      final router = contenedor.read(routerProvider);
      expect(
        router.routerDelegate.currentConfiguration.uri.toString(),
        Rutas.propietario(1),
      );
    });

    testWidgets('sin alertas lo dice', (tester) async {
      v.alertasPorClinica[1] = [];

      await abrirAlertas(tester);

      expect(find.text('No hay dosis vencidas ni por vencer.'), findsOneWidget);
    });

    testWidgets('si fallan ofrece reintentar', (tester) async {
      v.errorEnAlertas = errorDeApi(503, 'caído');

      await abrirAlertas(tester);

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('caído'), findsNothing);
    });
  });

  group('roles y aislamiento', () {
    testWidgets('recepción no ve la sección', (tester) async {
      await abrir(tester, roles: const ['recepcionista']);

      expect(enMenu('Vacunas'), findsNothing);
      expect(v.catalogosPedidos, isEmpty);
    });

    test('la guarda manda a sin permiso a quien no es administrador', () {
      ConSesion con(List<String> roles) => ConSesion(
        identidad: SesionFalsa(rolesDePrueba: const {}),
        clinicas: [clinica(1, roles: roles)],
        clinica: sesionDe(1, roles: roles),
      );
      final ruta = Uri.parse(Rutas.vacunas);

      expect(redirigir(con(['recepcionista']), ruta), Rutas.sinPermiso);
      expect(redirigir(con(['veterinario']), ruta), Rutas.sinPermiso);
      expect(redirigir(con(['clinica_admin']), ruta), isNull);
    });

    testWidgets('al cambiar de clínica se pide el catálogo de la nueva', (
      tester,
    ) async {
      await abrir(tester, clinicas: const [1, 2]);
      expect(find.text('Antirrábica'), findsOneWidget);

      await tester.tap(find.text('Cambiar de clínica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar').last);
      await tester.pumpAndSettle();
      await tester.tap(enMenu('Vacunas'));
      await tester.pumpAndSettle();

      expect(find.text('Antirrábica'), findsNothing);
      expect(find.text('Séxtuple canina'), findsOneWidget);
      expect(v.catalogosPedidos.first, 1);
      expect(v.catalogosPedidos.last, 2);
    });
  });

  test('los nombres del carnet piden inactivas solo si se indica', () async {
    final api = _ApiDeCatalogoFalsa();
    final repositorio = RepositorioDeExpediente(api);
    await repositorio.nombresDeVacunas();
    expect(api.parametros, isNull);
    await repositorio.nombresDeVacunas(incluirInactivas: true);
    expect(api.parametros, {'incluirInactivos': true});
  });

  test('el catálogo pide también las inactivas', () async {
    final api = _ApiDeCatalogoFalsa();
    await RepositorioDeVacunas(api).catalogo();
    expect(api.parametros, {'incluirInactivos': true});
  });
}

class _ApiDeCatalogoFalsa extends Fake implements ApiCliente {
  Map<String, Object?>? parametros;

  @override
  Future<T> obtener<T>(
    String ruta, {
    Map<String, Object?>? parametros,
    required T Function(Object? datos) convertir,
  }) async {
    this.parametros = parametros;
    return convertir(const <Object?>[]);
  }
}
