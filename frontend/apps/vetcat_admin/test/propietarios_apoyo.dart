import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/repositorio_de_expediente.dart';
import 'package:vetcat_admin/datos/repositorio_de_mascotas.dart';
import 'package:vetcat_admin/datos/repositorio_de_propietarios.dart';
import 'package:vetcat_admin/datos/repositorio_del_portal.dart';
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
  Sexo? sexo,
  DateTime? fechaNacimiento,
  num? pesoKg,
  String? notas,
  bool activo = true,
}) => MascotaResponse(
  id: id,
  propietarioId: propietarioId,
  nombre: nombre,
  especie: especie,
  raza: raza,
  sexo: sexo,
  fechaNacimiento: fechaNacimiento,
  pesoKg: pesoKg,
  notas: notas,
  activo: activo,
);

/// Cita pendiente de [mascotaId] con el veterinario 7.
CitaResponse citaFutura(int id, int mascotaId, DateTime inicio) => CitaResponse(
  id: id,
  mascotaId: mascotaId,
  veterinarioId: 7,
  tipo: TipoDeCita.consultorio,
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: EstadoDeCita.pendiente,
  mascotaNombre: 'Mascota $mascotaId',
  veterinarioNombre: 'Dra. Ruiz',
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

  /// Lo que se pidió con `incluirInactivos`, en orden.
  final List<bool> conInactivos = [];

  /// `('baja' | 'reactivar', propietarioId)`.
  final List<(String, int)> cambiosDeEstado = [];
  final List<Object> erroresDeEstado = [];

  /// Lo que devuelve `GET /citas`; `citasFuturas` filtra como el real.
  final List<CitaResponse> citas = [];
  final List<Set<int>> revisionesDeCitas = [];
  Object? errorAlRevisarCitas;

  /// El falso de mascotas que comparte estos datos.
  late final RepositorioDeMascotasFalso mascotas;

  /// El falso de la invitación al portal.
  final portal = RepositorioDelPortalFalso();

  /// El falso del historial y el carnet.
  final expediente = RepositorioDeExpedienteFalso();

  Map<int, PropietarioResponse> get _datos =>
      porClinica.putIfAbsent(_clinicaActiva(), () => {});

  @override
  Future<Pagina<ResultadoDeBusqueda>> buscar(
    String texto, {
    bool incluirInactivos = false,
  }) async {
    busquedas.add((_clinicaActiva(), texto));
    conInactivos.add(incluirInactivos);
    if (errorAlBuscar != null) throw errorAlBuscar!;
    final buscado = texto.toLowerCase();
    final resultados = <ResultadoDeBusqueda>[];
    for (final p in _datos.values) {
      if (!p.activo && !incluirInactivos) continue;
      if (p.nombre.toLowerCase().contains(buscado) ||
          p.telefono.contains(buscado)) {
        resultados.add(ResultadoDeBusqueda(propietario: p));
      }
      for (final m in p.mascotas) {
        if (!m.activo && !incluirInactivos) continue;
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
    final p = _datos[id] ?? (throw errorDeApi(404, 'No existe'));
    // Como el backend: la ficha solo trae las mascotas activas.
    return p.copyWith(mascotas: [...p.mascotas.where((m) => m.activo)]);
  }

  @override
  Future<PropietarioResponse> darDeBaja(int id) async {
    cambiosDeEstado.add(('baja', id));
    if (erroresDeEstado.isNotEmpty) throw erroresDeEstado.removeAt(0);
    final p = _datos[id]!;
    return _datos[id] = p.copyWith(
      activo: false,
      mascotas: [for (final m in p.mascotas) m.copyWith(activo: false)],
    );
  }

  @override
  Future<PropietarioResponse> reactivar(int id) async {
    cambiosDeEstado.add(('reactivar', id));
    if (erroresDeEstado.isNotEmpty) throw erroresDeEstado.removeAt(0);
    return _datos[id] = _datos[id]!.copyWith(activo: true);
  }

  @override
  Future<List<CitaResponse>> citasFuturas(
    Set<int> mascotaIds,
    DateTime ahora,
  ) async {
    revisionesDeCitas.add(mascotaIds);
    if (errorAlRevisarCitas != null) throw errorAlRevisarCitas!;
    return [
      for (final c in citas)
        if (mascotaIds.contains(c.mascotaId)) c,
    ];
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

/// Guarda las mascotas dentro de los propietarios de [propietarios], para
/// que la ficha recargada las muestre.
class RepositorioDeMascotasFalso implements RepositorioDeMascotas {
  RepositorioDeMascotasFalso(this.propietarios);

  final RepositorioDePropietariosFalso propietarios;

  /// `('alta', propietarioId, cuerpo)`, o `('editar' | 'baja' | 'reactivar',
  /// mascotaId, cuerpo)`.
  final List<(String, int, Map<String, Object?>)> guardadas = [];
  final List<Object> errores = [];
  int _siguiente = 500;

  MascotaResponse _guardar(int propietarioId, int id, MascotaRequest datos) {
    final dueno = propietarios._datos[propietarioId]!;
    final mascota = MascotaResponse(
      id: id,
      propietarioId: propietarioId,
      nombre: datos.nombre,
      especie: datos.especie,
      raza: datos.raza,
      sexo: datos.sexo,
      fechaNacimiento: datos.fechaNacimiento,
      pesoKg: datos.pesoKg,
      notas: datos.notas,
      activo: true,
    );
    propietarios._datos[propietarioId] = dueno.copyWith(
      mascotas: [
        for (final m in dueno.mascotas)
          if (m.id != id) m,
        mascota,
      ],
    );
    return mascota;
  }

  @override
  Future<MascotaResponse> registrar(
    int propietarioId,
    MascotaRequest datos,
  ) async {
    guardadas.add(('alta', propietarioId, datos.aJson()));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return _guardar(propietarioId, _siguiente++, datos);
  }

  @override
  Future<MascotaResponse> editar(int id, MascotaRequest datos) async {
    guardadas.add(('editar', id, datos.aJson()));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return _guardar(_duenoDe(id).id, id, datos);
  }

  PropietarioResponse _duenoDe(int mascotaId) => propietarios._datos.values
      .firstWhere((p) => p.mascotas.any((m) => m.id == mascotaId));

  MascotaResponse _marcar(int id, {required bool activo}) {
    final dueno = _duenoDe(id);
    late MascotaResponse cambiada;
    propietarios._datos[dueno.id] = dueno.copyWith(
      mascotas: [
        for (final m in dueno.mascotas)
          if (m.id == id) cambiada = m.copyWith(activo: activo) else m,
      ],
    );
    return cambiada;
  }

  @override
  Future<MascotaResponse> darDeBaja(int id) async {
    guardadas.add(('baja', id, const {}));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return _marcar(id, activo: false);
  }

  @override
  Future<MascotaResponse> reactivar(int id) async {
    guardadas.add(('reactivar', id, const {}));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    if (!_duenoDe(id).activo) {
      throw errorDeApi(409, 'Reactiva primero al propietario de la mascota');
    }
    return _marcar(id, activo: true);
  }
}

/// Historial y carnet de una sola mascota, con lo que se pidió.
class RepositorioDeExpedienteFalso implements RepositorioDeExpediente {
  List<ConsultaResumenResponse> consultas = [];

  /// Si es mayor que `consultas.length`, simula más páginas.
  int? total;
  final Map<int, ConsultaResponse> detalles = {};
  List<VacunaAplicada> aplicaciones = [];
  Map<int, String> nombres = {};

  /// `(mascotaId, pagina)` de cada página pedida.
  final List<(int, int)> paginas = [];
  final List<int> consultasLeidas = [];
  Object? errorEnHistorial;
  Object? errorEnCatalogo;
  final Map<int, List<ConsultaVersionResumenResponse>> listaDeVersiones = {};
  final Map<(int, int), ConsultaVersionResponse> contenidoDeVersiones = {};
  Object? errorEnVersiones;

  /// `(consultaId, numero)` de cada versión pedida.
  final List<(int, int)> versionesLeidas = [];

  /// Vacunas dadas de baja: solo salen si se piden (administrador).
  Map<int, String> nombresDeInactivas = {};
  final List<bool> inactivasPedidas = [];

  @override
  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId,
    int pagina,
  ) async {
    paginas.add((mascotaId, pagina));
    if (errorEnHistorial != null) throw errorEnHistorial!;
    return Pagina(
      contenido: consultas,
      pagina: pagina,
      tamano: consultasPorPagina,
      total: total ?? consultas.length,
    );
  }

  @override
  Future<ConsultaResponse> consulta(int id) async {
    consultasLeidas.add(id);
    return detalles[id] ?? (throw errorDeApi(404, 'No existe'));
  }

  @override
  Future<List<ConsultaVersionResumenResponse>> versiones(int id) async {
    if (errorEnVersiones != null) throw errorEnVersiones!;
    return listaDeVersiones[id] ?? const [];
  }

  @override
  Future<ConsultaVersionResponse> version(int id, int numero) async {
    versionesLeidas.add((id, numero));
    return contenidoDeVersiones[(id, numero)] ??
        (throw errorDeApi(404, 'No existe'));
  }

  @override
  Future<List<VacunaAplicada>> carnet(int mascotaId) async => aplicaciones;

  @override
  Future<Map<int, String>> nombresDeVacunas({
    bool incluirInactivas = false,
  }) async {
    inactivasPedidas.add(incluirInactivas);
    if (errorEnCatalogo != null) throw errorEnCatalogo!;
    return {...nombres, if (incluirInactivas) ...nombresDeInactivas};
  }
}

/// `('invitar' | 'codigo', propietarioId)`.
class RepositorioDelPortalFalso implements RepositorioDelPortal {
  final List<(String, int)> pedidos = [];
  final List<Object> errores = [];
  DateTime expiraEn = DateTime.utc(2026, 12, 10, 18, 30);

  @override
  Future<DateTime> invitar(int propietarioId) async {
    pedidos.add(('invitar', propietarioId));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return expiraEn;
  }

  @override
  Future<CodigoDeVinculacion> generarCodigo(int propietarioId) async {
    pedidos.add(('codigo', propietarioId));
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return (codigo: 'K7P2-9QXM', expiraEn: expiraEn);
  }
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
  final mascotas = RepositorioDeMascotasFalso(repositorio);
  repositorio.mascotas = mascotas;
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
        repositorioDeMascotasProvider.overrideWithValue(mascotas),
        repositorioDelPortalProvider.overrideWithValue(repositorio.portal),
        repositorioDeExpedienteProvider.overrideWithValue(
          repositorio.expediente,
        ),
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
