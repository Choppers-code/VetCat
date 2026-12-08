import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/repositorio_de_propietarios.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

PropietarioResponse propietario(
  int id,
  String nombre, {
  String telefono = '5550001',
  String? correo,
  String? direccion,
  bool activo = true,
  List<MascotaResponse> mascotas = const [],
}) => PropietarioResponse(
  id: id,
  nombre: nombre,
  telefono: telefono,
  correo: correo,
  direccion: direccion,
  activo: activo,
  mascotas: mascotas,
);

MascotaResponse mascota(
  int id,
  int propietarioId,
  String nombre, {
  Especie especie = Especie.perro,
  String? raza,
}) => MascotaResponse(
  id: id,
  propietarioId: propietarioId,
  nombre: nombre,
  especie: especie,
  raza: raza,
  activo: true,
);

/// Propietarios por clínica, como el esquema de cada una: lo que se pide
/// siempre va a la clínica de la última sesión abierta.
class RepositorioDePropietariosFalso implements RepositorioDePropietarios {
  RepositorioDePropietariosFalso(this._clinicaActiva);

  final int Function() _clinicaActiva;

  final Map<int, Map<int, PropietarioResponse>> porClinica = {
    1: {
      1: propietario(
        1,
        'Ana Torres',
        correo: 'ana@correo.mx',
        mascotas: [mascota(10, 1, 'Firulais', raza: 'Criollo')],
      ),
    },
    2: {2: propietario(2, 'Beto Sur')},
  };
  final List<(int, String)> busquedas = [];
  final List<(int?, PropietarioRequest)> guardados = [];
  final List<Object> erroresAlGuardar = [];
  Object? errorAlBuscar;
  Object? errorAlLeer;
  int _siguiente = 100;

  Map<int, PropietarioResponse> get _datos =>
      porClinica.putIfAbsent(_clinicaActiva(), () => {});

  @override
  Future<Pagina<ResultadoDeBusqueda>> buscar(String texto) async {
    busquedas.add((_clinicaActiva(), texto));
    if (errorAlBuscar != null) throw errorAlBuscar!;
    final buscado = texto.toLowerCase();
    final resultados = <ResultadoDeBusqueda>[];
    for (final p in _datos.values) {
      if (p.nombre.toLowerCase().contains(buscado) ||
          p.telefono.contains(buscado)) {
        resultados.add(ResultadoDeBusqueda(propietario: p));
      }
      for (final m in p.mascotas) {
        if (m.nombre.toLowerCase().contains(buscado)) {
          resultados.add(ResultadoDeBusqueda(propietario: p, mascota: m));
        }
      }
    }
    return Pagina(
      contenido: resultados,
      pagina: 0,
      tamano: 20,
      total: resultados.length,
    );
  }

  @override
  Future<PropietarioResponse> ficha(int id) async {
    if (errorAlLeer != null) throw errorAlLeer!;
    return _datos[id] ?? (throw errorDeApi(404, 'No existe'));
  }

  PropietarioResponse _guardar(int? id, PropietarioRequest datos) {
    guardados.add((id, datos));
    if (erroresAlGuardar.isNotEmpty) throw erroresAlGuardar.removeAt(0);
    final nuevoId = id ?? _siguiente++;
    return _datos[nuevoId] = PropietarioResponse(
      id: nuevoId,
      nombre: datos.nombre,
      telefono: datos.telefono,
      correo: datos.correo,
      direccion: datos.direccion,
      activo: true,
      mascotas: _datos[nuevoId]?.mascotas ?? const [],
    );
  }

  @override
  Future<PropietarioResponse> registrar(PropietarioRequest datos) async =>
      _guardar(null, datos);

  @override
  Future<PropietarioResponse> editar(int id, PropietarioRequest datos) async =>
      _guardar(id, datos);
}

/// Arranca la consola con sesión en [clinicas] (entra en la primera si es la
/// única) y abre Propietarios si el menú lo ofrece.
Future<RepositorioDePropietariosFalso> abrirPropietarios(
  WidgetTester tester,
  Entorno e, {
  List<String> roles = const ['clinica_admin'],
  List<String> funciones = const ['ventas'],
  List<int> clinicas = const [1],
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repositorio = RepositorioDePropietariosFalso(
    () => e.sesiones.aperturas.last,
  );
  e.auth.alProcesar = SesionFalsa(rolesDePrueba: const {});
  e.sesiones.lista = [for (final id in clinicas) clinica(id, roles: roles)];
  for (final id in clinicas) {
    e.sesiones.alAbrir[id] = sesionDe(id, roles: roles, funciones: funciones);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...e.overrides,
        repositorioDePropietariosProvider.overrideWithValue(repositorio),
      ],
      child: const VetcatAdmin(),
    ),
  );
  await tester.pumpAndSettle();
  if (clinicas.length > 1) {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Clínicas'),
      ),
    );
    await tester.pumpAndSettle();
    await entrarEnClinica(tester, 0);
  }
  await irAPropietarios(tester);
  return repositorio;
}

Future<void> entrarEnClinica(WidgetTester tester, int posicion) async {
  await tester.tap(find.text('Entrar').at(posicion));
  await tester.pumpAndSettle();
}

Future<void> irAPropietarios(WidgetTester tester) async {
  final enlace = find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text('Propietarios'),
  );
  if (enlace.evaluate().isEmpty) return;
  await tester.tap(enlace);
  await tester.pumpAndSettle();
}

Future<void> buscar(WidgetTester tester, String texto) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Buscar propietario o mascota'),
    texto,
  );
  await tester.tap(find.widgetWithText(OutlinedButton, 'Buscar'));
  await tester.pumpAndSettle();
}

/// Navega como si se escribiera la dirección en el navegador.
Future<void> abrirRuta(WidgetTester tester, String ruta) async {
  GoRouter.of(tester.element(find.byType(NavigationRail))).go(ruta);
  await tester.pumpAndSettle();
}
