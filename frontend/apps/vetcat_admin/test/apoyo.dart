import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/modelos_de_inventario.dart';
import 'package:vetcat_admin/datos/modelos_de_personal.dart';
import 'package:vetcat_admin/datos/modelos_de_plan.dart';
import 'package:vetcat_admin/datos/modelos_de_plataforma.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/datos/repositorio_de_configuracion.dart';
import 'package:vetcat_admin/datos/repositorio_de_inventario.dart';
import 'package:vetcat_admin/datos/repositorio_de_personal.dart';
import 'package:vetcat_admin/datos/repositorio_de_plan_de_clinica.dart';
import 'package:vetcat_admin/datos/repositorio_de_plataforma.dart';
import 'package:vetcat_admin/datos/repositorio_de_sesion.dart';
import 'package:vetcat_admin/datos/selector_de_imagen.dart';
import 'package:vetcat_admin/features/sesion/acceso.dart';
import 'package:vetcat_admin/sesion/enlace_externo_memoria.dart';
import 'package:vetcat_admin/sesion/autenticador.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_admin/sesion/credencial.dart';
import 'package:vetcat_core/vetcat_core.dart';

/// Identidad de Keycloak sin red: solo lo que la consola consulta.
class SesionFalsa extends SesionOidc {
  SesionFalsa({
    this.rolesDePrueba = const {'super_admin'},
    this.acceso = 'token-identidad',
    DateTime? vence,
  }) : _vence = vence ?? DateTime.now().add(const Duration(minutes: 5));

  final Set<String> rolesDePrueba;
  final DateTime _vence;

  @override
  final String acceso;

  @override
  String? get idToken => 'id-token';

  @override
  DateTime get vence => _vence;

  @override
  Set<String> get roles => rolesDePrueba;

  bool renovable = true;
  int renovaciones = 0;
  int cierres = 0;

  @override
  Future<bool> renovar() async {
    renovaciones++;
    return renovable;
  }

  @override
  Future<void> cerrar() async {
    cierres++;
  }
}

class AutenticadorFalso implements Autenticador {
  SesionOidc? alIniciar;
  Object? errorAlIniciar;
  int inicios = 0;
  final List<(String, String)> intentos = [];

  @override
  Future<SesionOidc> iniciar({
    required String correo,
    required String contrasena,
  }) async {
    inicios++;
    intentos.add((correo, contrasena));
    if (errorAlIniciar != null) throw errorAlIniciar!;
    return alIniciar ?? SesionFalsa();
  }

  @override
  Future<SesionOidc?> restaurar() async {
    if (errorAlIniciar != null) throw errorAlIniciar!;
    return alIniciar;
  }
}

class RepositorioDeSesionFalso implements RepositorioDeSesion {
  List<ClinicaDelUsuario> lista = const [];
  final Map<int, Object> alAbrir = {};
  final List<int> aperturas = [];

  @override
  Future<List<ClinicaDelUsuario>> clinicas() async => lista;

  @override
  Future<SesionResponse> abrir(int clinicaId) async {
    aperturas.add(clinicaId);
    final respuesta = alAbrir[clinicaId] ?? sesionDe(clinicaId);
    if (respuesta is SesionResponse) return respuesta;
    throw respuesta;
  }
}

class RepositorioDePlataformaFalso implements RepositorioDePlataforma {
  List<PlanDePlataforma> catalogoDePlanes = [planDePlataforma(1, 'Básico')];
  List<ClinicaDePlataforma> listaDeClinicas = [
    clinicaDePlataforma(1, 'Clínica Uno'),
  ];
  Object? errorAlListarPlanes;
  Object? errorAlListarClinicas;
  Object? errorAlGuardar;

  final List<PlanRequest> planesCreados = [];
  final List<(int, PlanRequest)> planesEditados = [];
  final List<(int, int)> planesAsignados = [];
  final List<(int, PagoPlanRequest)> pagos = [];
  final List<AltaClinicaRequest> altas = [];

  /// Detalle que devuelve cada clínica; [errorAlDetalle] hace fallar la
  /// lectura y [errorAlGuardar] cualquier cambio.
  Map<int, ClinicaDetalle> detalles = {1: clinicaDetalle(1, 'Clínica Uno')};
  Object? errorAlDetalle;
  final List<(int, EditarClinicaRequest)> ediciones = [];
  final List<(int, String)> cambiosDeEstado = [];

  @override
  Future<List<PlanDePlataforma>> planes() async {
    if (errorAlListarPlanes != null) throw errorAlListarPlanes!;
    return catalogoDePlanes;
  }

  @override
  Future<List<ClinicaDePlataforma>> clinicas() async {
    if (errorAlListarClinicas != null) throw errorAlListarClinicas!;
    return listaDeClinicas;
  }

  @override
  Future<PlanDePlataforma> crearPlan(PlanRequest plan) async {
    if (errorAlGuardar != null) throw errorAlGuardar!;
    planesCreados.add(plan);
    final nuevo = PlanDePlataforma(
      id: 99,
      nombre: plan.nombre,
      descripcion: plan.descripcion,
      activo: plan.activo,
      funciones: plan.funciones,
      limites: plan.limites,
    );
    catalogoDePlanes = [...catalogoDePlanes, nuevo];
    return nuevo;
  }

  @override
  Future<PlanDePlataforma> editarPlan(int id, PlanRequest plan) async {
    if (errorAlGuardar != null) throw errorAlGuardar!;
    planesEditados.add((id, plan));
    return PlanDePlataforma(
      id: id,
      nombre: plan.nombre,
      descripcion: plan.descripcion,
      activo: plan.activo,
      funciones: plan.funciones,
      limites: plan.limites,
    );
  }

  @override
  Future<ClinicaCreada> darDeAlta(AltaClinicaRequest alta) async {
    altas.add(alta);
    if (errorAlGuardar != null) throw errorAlGuardar!;
    final nueva = clinicaDePlataforma(50, alta.nombre);
    listaDeClinicas = [...listaDeClinicas, nueva];
    return ClinicaCreada(id: 50, nombre: alta.nombre, estado: 'ACTIVA');
  }

  @override
  Future<ClinicaDetalle> detalle(int clinicaId) async {
    if (errorAlDetalle != null) throw errorAlDetalle!;
    return detalles[clinicaId] ?? (throw errorDeApi(404, 'No existe'));
  }

  Future<ClinicaDetalle> _cambiar(
    int clinicaId,
    String accion,
    ClinicaDetalle Function(ClinicaDetalle) cambio,
  ) async {
    cambiosDeEstado.add((clinicaId, accion));
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return detalles[clinicaId] = cambio(detalles[clinicaId]!);
  }

  @override
  Future<ClinicaDetalle> editar(int clinicaId, EditarClinicaRequest datos) {
    ediciones.add((clinicaId, datos));
    return _cambiar(
      clinicaId,
      'editar',
      (c) => clinicaDetalle(
        clinicaId,
        datos.nombre,
        estado: c.estado,
        zonaHoraria: datos.zonaHoraria,
        correoContacto: datos.correoContacto,
      ),
    );
  }

  @override
  Future<ClinicaDetalle> suspender(int clinicaId) => _cambiar(
    clinicaId,
    'suspender',
    (c) => clinicaDetalle(clinicaId, c.nombre, estado: 'SUSPENDIDA'),
  );

  @override
  Future<ClinicaDetalle> reactivar(int clinicaId) => _cambiar(
    clinicaId,
    'reactivar',
    (c) => clinicaDetalle(clinicaId, c.nombre),
  );

  @override
  Future<ClinicaDetalle> darDeBaja(int clinicaId, String nombre) => _cambiar(
    clinicaId,
    'baja:$nombre',
    (c) => clinicaDetalle(clinicaId, c.nombre, estado: 'BAJA'),
  );

  @override
  Future<PlanAsignado> asignarPlan({
    required int clinicaId,
    required int planId,
  }) async {
    planesAsignados.add((clinicaId, planId));
    final plan = catalogoDePlanes.firstWhere((p) => p.id == planId);
    return PlanAsignado(
      clinicaId: clinicaId,
      clinicaNombre: 'Clínica $clinicaId',
      planId: planId,
      planNombre: plan.nombre,
    );
  }

  @override
  Future<PagoPlan> registrarPago(int clinicaId, PagoPlanRequest pago) async {
    pagos.add((clinicaId, pago));
    return PagoPlan(
      clinicaId: clinicaId,
      monto: pago.monto,
      periodoDesde: pago.periodoDesde,
      periodoHasta: pago.periodoHasta,
      vigenteHasta: pago.periodoHasta,
      reactivada: false,
    );
  }
}

class RepositorioDeInventarioFalso implements RepositorioDeInventario {
  List<ConceptoDeCaja> listaDeConceptos = [
    const ConceptoDeCaja(
      id: 1,
      nombre: 'Vacuna antirrábica',
      tipo: 'PRODUCTO',
      activo: true,
    ),
    const ConceptoDeCaja(
      id: 2,
      nombre: 'Alimento premium',
      tipo: 'PRODUCTO',
      activo: true,
    ),
    const ConceptoDeCaja(
      id: 3,
      nombre: 'Consulta general',
      tipo: 'SERVICIO',
      activo: true,
    ),
  ];
  List<ProductoDeInventario> listaDeProductos = [
    const ProductoDeInventario(
      productoId: 1,
      unidad: 'dosis',
      stockMinimo: 5,
      tieneCaducidad: true,
      existencia: 12,
    ),
  ];
  List<MovimientoDeInventario> historial = [];
  List<AlertaDeStockBajo> alertasDeStock = [];
  List<AlertaDeCaducidad> alertasDeCaducidad = [];
  Object? errorAlRegistrarEntrada;

  final List<(int, String, int, bool)> configurados = [];
  final List<(int, int, String?)> entradas = [];
  final List<(int, int, String)> ajustes = [];
  final List<int> retiradas = [];
  int consultasDeProductos = 0;

  @override
  Future<List<ConceptoDeCaja>> conceptos() async => listaDeConceptos;

  @override
  Future<List<ProductoDeInventario>> productos() async {
    consultasDeProductos++;
    return listaDeProductos;
  }

  @override
  Future<void> configurarProducto(
    int productoId, {
    required String unidad,
    required int stockMinimo,
    required bool tieneCaducidad,
  }) async =>
      configurados.add((productoId, unidad, stockMinimo, tieneCaducidad));

  @override
  Future<void> ajustar(
    int productoId, {
    required int cantidad,
    required String motivo,
  }) async => ajustes.add((productoId, cantidad, motivo));

  @override
  Future<List<MovimientoDeInventario>> movimientos(int productoId) async =>
      historial;

  @override
  Future<List<AlertaDeStockBajo>> stockBajo() async => alertasDeStock;

  @override
  Future<List<AlertaDeCaducidad>> caducidades() async => alertasDeCaducidad;

  @override
  Future<void> retirarEntrada(int entradaId) async => retiradas.add(entradaId);

  @override
  Future<void> registrarEntrada(
    int productoId, {
    required int cantidad,
    String? fechaCaducidad,
  }) async {
    if (errorAlRegistrarEntrada != null) throw errorAlRegistrarEntrada!;
    entradas.add((productoId, cantidad, fechaCaducidad));
  }
}

class RepositorioDePlanDeClinicaFalso implements RepositorioDePlanDeClinica {
  PlanDeClinica? respuesta;
  Object? error;
  int llamadas = 0;

  @override
  Future<PlanDeClinica> miPlan() async {
    llamadas++;
    if (error != null) throw error!;
    return respuesta ?? planDeClinica();
  }
}

/// Personal en memoria: aplica los cambios como el backend para que la lista
/// refrescada los muestre. [error] hace fallar la siguiente operación.
class RepositorioDePersonalFalso implements RepositorioDePersonal {
  List<MiembroDelPersonal> lista = [
    miembro('a', nombre: 'Ana Torres', roles: ['clinica_admin']),
  ];
  Object? errorAlListar;
  Object? error;
  int listados = 0;

  /// Si se asigna, el alta espera a que se complete (POST en vuelo).
  Future<void>? esperaAlAgregar;
  final List<PersonalRequest> altas = [];
  final List<(String, RolesRequest)> cambios = [];
  final List<String> desactivados = [];
  final List<String> reactivados = [];

  @override
  Future<List<MiembroDelPersonal>> personal() async {
    listados++;
    if (errorAlListar != null) throw errorAlListar!;
    return lista;
  }

  @override
  Future<MiembroDelPersonal> agregar(PersonalRequest datos) async {
    if (esperaAlAgregar != null) await esperaAlAgregar;
    if (error != null) throw error!;
    altas.add(datos);
    final nuevo = miembro(
      'alta-${altas.length}',
      nombre: datos.nombre.trim(),
      roles: datos.roles,
    );
    lista = [...lista, nuevo];
    return nuevo;
  }

  @override
  Future<MiembroDelPersonal> cambiarRoles(String id, RolesRequest datos) async {
    if (error != null) throw error!;
    cambios.add((id, datos));
    final actual = lista.firstWhere((m) => m.keycloakId == id);
    final nombre = datos.aJson()['nombre'] as String?;
    return _reemplazar(
      miembro(
        id,
        nombre: nombre ?? actual.nombre,
        roles: datos.roles,
        activo: actual.activo,
      ),
    );
  }

  @override
  Future<MiembroDelPersonal> desactivar(String id) async {
    if (error != null) throw error!;
    desactivados.add(id);
    return _conEstado(id, activo: false);
  }

  @override
  Future<MiembroDelPersonal> reactivar(String id) async {
    if (error != null) throw error!;
    reactivados.add(id);
    return _conEstado(id, activo: true);
  }

  MiembroDelPersonal _conEstado(String id, {required bool activo}) {
    final actual = lista.firstWhere((m) => m.keycloakId == id);
    return _reemplazar(
      miembro(id, nombre: actual.nombre, roles: actual.roles, activo: activo),
    );
  }

  MiembroDelPersonal _reemplazar(MiembroDelPersonal nuevo) {
    lista = [
      for (final m in lista) m.keycloakId == nuevo.keycloakId ? nuevo : m,
    ];
    return nuevo;
  }
}

MiembroDelPersonal miembro(
  String id, {
  String? nombre,
  List<String> roles = const ['veterinario'],
  bool activo = true,
}) => MiembroDelPersonal(
  keycloakId: id,
  nombre: nombre,
  roles: roles,
  activo: activo,
);

ClinicaDelUsuario clinica(
  int id, {
  String estado = 'ACTIVA',
  List<String> roles = const ['clinica_admin'],
}) => ClinicaDelUsuario(
  id: id,
  nombre: 'Clínica $id',
  estado: estado,
  roles: roles,
);

SesionResponse sesionDe(
  int id, {
  String token = 'token-clinica',
  List<String> roles = const ['clinica_admin'],
  List<String> funciones = const ['ventas', 'reportes'],
}) => SesionResponse(
  token: token,
  clinicaId: id,
  nombre: 'Clínica $id',
  roles: roles,
  funciones: funciones,
);

PlanDePlataforma planDePlataforma(
  int id,
  String nombre, {
  bool activo = true,
  List<String> funciones = const ['ventas'],
  Map<String, int> limites = const {'usuarios': 5},
}) => PlanDePlataforma(
  id: id,
  nombre: nombre,
  activo: activo,
  funciones: funciones,
  limites: limites,
);

ClinicaDePlataforma clinicaDePlataforma(
  int id,
  String nombre, {
  String estado = 'ACTIVA',
  String? plan = 'Básico',
  String? vigenteHasta = '2026-12-31',
}) => ClinicaDePlataforma(
  id: id,
  nombre: nombre,
  estado: estado,
  plan: plan,
  vigenteHasta: vigenteHasta,
  usuariosActivos: 3,
  mascotasActivas: 8,
);

ClinicaDetalle clinicaDetalle(
  int id,
  String nombre, {
  String estado = 'ACTIVA',
  String zonaHoraria = 'America/Mexico_City',
  String? correoContacto = 'hola@uno.mx',
}) => ClinicaDetalle(
  id: id,
  nombre: nombre,
  estado: estado,
  correoContacto: correoContacto,
  telefonoContacto: '5551234',
  zonaHoraria: zonaHoraria,
  plan: 'Básico',
  vigenteHasta: '2026-12-31',
  creadaEn: '2026-11-01T15:00:00Z',
  usuariosActivos: 3,
  mascotasActivas: 8,
  limites: const [
    UsoDeLimite(recurso: 'usuarios', maximo: 5, uso: 3),
    UsoDeLimite(recurso: 'mascotas', maximo: 0, uso: 8),
  ],
);

PlanDeClinica planDeClinica({
  String nombre = 'Básico',
  List<String> funciones = const ['ventas', 'reportes'],
  VigenciaDePlan? vigencia,
  List<UsoDeLimite> limites = const [
    UsoDeLimite(recurso: 'mascotas', maximo: 10, uso: 4),
  ],
}) => PlanDeClinica(
  nombre: nombre,
  funciones: funciones,
  vigencia:
      vigencia ??
      const VigenciaDePlan(
        hasta: '2026-12-31',
        diasRestantes: 24,
        enGracia: false,
        vencida: false,
      ),
  limites: limites,
);

ErrorDeApi errorDeApi(int estado, String mensaje) => ErrorDeApi(
  tipo: ErrorDeApi.tipoPorEstado(estado),
  mensaje: mensaje,
  codigoHttp: estado,
);

class SelectorDeImagenFalso implements SelectorDeImagen {
  ImagenElegida? imagen;
  Object? error;
  int elecciones = 0;

  @override
  Future<ImagenElegida?> elegir() async {
    elecciones++;
    if (error != null) throw error!;
    return imagen;
  }
}

/// PNG transparente de 1x1, válido para `Image.memory`.
final pngMinimo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
  'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Abre la consola en Configuración, opcionalmente en una pestaña.
Future<void> abrirConfiguracion(
  WidgetTester tester,
  Entorno e, {
  String? pestana,
  Set<String> roles = const {'clinica_admin'},
}) async {
  tester.view.physicalSize = const Size(1600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  e.auth.alIniciar = SesionFalsa(rolesDePrueba: roles);
  e.sesiones.lista = [clinica(1, roles: roles.toList())];
  e.sesiones.alAbrir[1] = sesionDe(1, roles: roles.toList());
  await e.abrir(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('Ajustes'),
    ),
  );
  await tester.pumpAndSettle();
  if (pestana != null) {
    await tester.tap(find.text(pestana));
    await tester.pumpAndSettle();
  }
}

class RepositorioDeConfiguracionFalso implements RepositorioDeConfiguracion {
  DatosDeClinica actuales = const DatosDeClinica(
    nombre: 'Clínica Uno',
    direccion: 'Av. Siempre Viva 742',
    telefono: '555 123 4567',
    zonaHoraria: 'America/Mexico_City',
  );
  Object? errorAlLeer;
  Object? errorAlGuardar;
  final List<DatosDeClinicaRequest> guardados = [];

  LogoDeClinica? logoActual;
  Object? errorAlLeerLogo;
  Object? errorAlSubirLogo;
  final List<(List<int>, String)> logosSubidos = [];
  int logosQuitados = 0;

  @override
  Future<DatosDeClinica> datos() async {
    if (errorAlLeer != null) throw errorAlLeer!;
    return actuales;
  }

  @override
  Future<DatosDeClinica> guardarDatos(DatosDeClinicaRequest datos) async {
    guardados.add(datos);
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return actuales = DatosDeClinica(
      nombre: datos.nombre,
      direccion: datos.direccion,
      telefono: datos.telefono,
      correo: datos.correo,
      horarioAtencion: datos.horarioAtencion,
      zonaHoraria: actuales.zonaHoraria,
    );
  }

  @override
  Future<LogoDeClinica?> logo() async {
    if (errorAlLeerLogo != null) throw errorAlLeerLogo!;
    return logoActual;
  }

  @override
  Future<void> subirLogo(List<int> bytes, String tipo) async {
    if (errorAlSubirLogo != null) throw errorAlSubirLogo!;
    logosSubidos.add((bytes, tipo));
    logoActual = LogoDeClinica(bytes: bytes, tipo: tipo);
  }

  @override
  Future<void> quitarLogo() async {
    logosQuitados++;
    logoActual = null;
  }

  List<Consultorio> listaDeConsultorios = [
    const Consultorio(id: 1, nombre: 'Consultorio 1', activo: true),
  ];
  List<Horario> listaDeHorarios = [];
  List<HorarioVeterinario> listaDeHorariosVeterinario = [];
  List<CitaAfectada> afectadas = [];
  List<Veterinario> listaDeVeterinarios = [
    const Veterinario(id: 1, keycloakId: 'a', nombre: 'Dra. Ana'),
  ];
  Object? errorAlListar;
  Object? errorAlGuardarConsultorio;
  Object? errorAlGuardarHorario;
  final List<String> consultoriosCreados = [];
  final List<(int, String, bool)> consultoriosEditados = [];
  final List<HorarioRequest> horariosCreados = [];
  final List<(int, HorarioRequest)> horariosEditados = [];
  final List<HorarioVeterinarioRequest> horariosVeterinarioCreados = [];
  final List<(int, HorarioVeterinarioRequest)> horariosVeterinarioEditados = [];

  @override
  Future<List<Consultorio>> consultorios() async {
    if (errorAlListar != null) throw errorAlListar!;
    return listaDeConsultorios;
  }

  @override
  Future<Consultorio> crearConsultorio(String nombre) async {
    if (errorAlGuardarConsultorio != null) throw errorAlGuardarConsultorio!;
    consultoriosCreados.add(nombre);
    final nuevo = Consultorio(
      id: listaDeConsultorios.length + 1,
      nombre: nombre,
      activo: true,
    );
    listaDeConsultorios = [...listaDeConsultorios, nuevo];
    return nuevo;
  }

  @override
  Future<Consultorio> editarConsultorio(
    int id,
    String nombre,
    bool activo,
  ) async {
    if (errorAlGuardarConsultorio != null) throw errorAlGuardarConsultorio!;
    consultoriosEditados.add((id, nombre, activo));
    listaDeConsultorios = [
      for (final c in listaDeConsultorios)
        if (c.id == id)
          Consultorio(id: id, nombre: nombre, activo: activo)
        else
          c,
    ];
    return listaDeConsultorios.firstWhere((c) => c.id == id);
  }

  @override
  Future<List<CitaAfectada>> citasAfectadasDeConsultorio(
    int consultorioId,
  ) async {
    if (errorAlListar != null) throw errorAlListar!;
    return afectadas;
  }

  @override
  Future<List<CitaAfectada>> citasAfectadasDeVeterinario(
    int veterinarioId,
  ) async {
    if (errorAlListar != null) throw errorAlListar!;
    return afectadas;
  }

  @override
  Future<List<Horario>> horarios() async {
    if (errorAlListar != null) throw errorAlListar!;
    return listaDeHorarios;
  }

  @override
  Future<Horario> crearHorario(HorarioRequest horario) async {
    if (errorAlGuardarHorario != null) throw errorAlGuardarHorario!;
    horariosCreados.add(horario);
    final nuevo = Horario(
      id: listaDeHorarios.length + 1,
      consultorioId: horario.consultorioId,
      esCierre: horario.esCierre,
      activo: true,
      diaSemana: horario.diaSemana,
      fecha: horario.fecha,
      horaInicio: horario.horaInicio,
      horaFin: horario.horaFin,
    );
    listaDeHorarios = [...listaDeHorarios, nuevo];
    return nuevo;
  }

  @override
  Future<Horario> editarHorario(int id, HorarioRequest horario) async {
    if (errorAlGuardarHorario != null) throw errorAlGuardarHorario!;
    horariosEditados.add((id, horario));
    return listaDeHorarios.firstWhere((h) => h.id == id);
  }

  @override
  Future<List<HorarioVeterinario>> horariosVeterinario({
    int? veterinarioId,
  }) async {
    if (errorAlListar != null) throw errorAlListar!;
    return listaDeHorariosVeterinario;
  }

  @override
  Future<HorarioVeterinario> crearHorarioVeterinario(
    HorarioVeterinarioRequest horario,
  ) async {
    if (errorAlGuardarHorario != null) throw errorAlGuardarHorario!;
    horariosVeterinarioCreados.add(horario);
    final nuevo = HorarioVeterinario(
      id: listaDeHorariosVeterinario.length + 1,
      veterinarioId: horario.veterinarioId,
      diaSemana: horario.diaSemana,
      horaInicio: horario.horaInicio,
      horaFin: horario.horaFin,
      activo: true,
    );
    listaDeHorariosVeterinario = [...listaDeHorariosVeterinario, nuevo];
    return nuevo;
  }

  @override
  Future<HorarioVeterinario> editarHorarioVeterinario(
    int id,
    HorarioVeterinarioRequest horario,
  ) async {
    if (errorAlGuardarHorario != null) throw errorAlGuardarHorario!;
    horariosVeterinarioEditados.add((id, horario));
    return listaDeHorariosVeterinario.firstWhere((h) => h.id == id);
  }

  @override
  Future<List<Veterinario>> veterinarios() async {
    if (errorAlListar != null) throw errorAlListar!;
    return listaDeVeterinarios;
  }

  List<Bloqueo> listaDeBloqueos = [];
  List<CitaDeAgenda> agenda = [];
  Object? errorAlCrearBloqueo;
  Object? errorAlEliminarBloqueo;
  final List<BloqueoRequest> bloqueosCreados = [];
  final List<int> bloqueosEliminados = [];
  final List<(String, String)> rangosDeAgenda = [];

  @override
  Future<List<Bloqueo>> bloqueos(
    DateTime desde,
    DateTime hasta, {
    String? zona,
  }) async {
    if (errorAlListar != null) throw errorAlListar!;
    return listaDeBloqueos;
  }

  @override
  Future<Bloqueo> crearBloqueo(BloqueoRequest bloqueo) async {
    if (errorAlCrearBloqueo != null) throw errorAlCrearBloqueo!;
    bloqueosCreados.add(bloqueo);
    return Bloqueo(
      id: listaDeBloqueos.length + 1,
      veterinarioId: bloqueo.veterinarioId,
      consultorioId: bloqueo.consultorioId,
      inicio: bloqueo.inicio,
      fin: bloqueo.fin,
      motivo: bloqueo.motivo,
      activo: true,
      citasCanceladas: agenda.length,
    );
  }

  @override
  Future<Bloqueo> eliminarBloqueo(int id) async {
    if (errorAlEliminarBloqueo != null) throw errorAlEliminarBloqueo!;
    bloqueosEliminados.add(id);
    return listaDeBloqueos.firstWhere((b) => b.id == id);
  }

  @override
  Future<List<CitaDeAgenda>> citasDeAgenda({
    required String desde,
    required String hasta,
    int? veterinarioId,
    int? consultorioId,
  }) async {
    if (errorAlListar != null) throw errorAlListar!;
    rangosDeAgenda.add((desde, hasta));
    return agenda;
  }
}

/// Todo lo que una prueba necesita, ya conectado y sin red.
class Entorno {
  final auth = AutenticadorFalso();
  String emisorKeycloak = '';
  final enlace = EnlaceExternoEnMemoria();
  final sesiones = RepositorioDeSesionFalso();
  final plataforma = RepositorioDePlataformaFalso();
  final plan = RepositorioDePlanDeClinicaFalso();
  final personal = RepositorioDePersonalFalso();
  final inventario = RepositorioDeInventarioFalso();
  final configuracion = RepositorioDeConfiguracionFalso();
  final selectorDeImagen = SelectorDeImagenFalso();

  List<Override> get overrides => [
    autenticadorProvider.overrideWithValue(auth),
    emisorKeycloakProvider.overrideWithValue(emisorKeycloak),
    enlaceExternoProvider.overrideWithValue(enlace),
    repositorioDeSesionProvider.overrideWithValue(sesiones),
    repositorioDePlataformaProvider.overrideWithValue(plataforma),
    repositorioDePlanDeClinicaProvider.overrideWithValue(plan),
    repositorioDePersonalProvider.overrideWithValue(personal),
    repositorioDeInventarioProvider.overrideWithValue(inventario),
    repositorioDeConfiguracionProvider.overrideWithValue(configuracion),
    selectorDeImagenProvider.overrideWithValue(selectorDeImagen),
  ];

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const VetcatAdmin()),
    );
    await tester.pumpAndSettle();
  }

  /// Escribe las credenciales en el formulario de acceso y pulsa Entrar.
  Future<void> entrar(
    WidgetTester tester, {
    String correo = 'dos.clinicas@vetcat.dev',
    String clave = 'Demo-solo-local-2026',
  }) async {
    await tester.enterText(find.byKey(claveCorreo), correo);
    await tester.enterText(find.byKey(claveContrasena), clave);
    await tester.tap(find.byKey(claveEntrar));
    await tester.pumpAndSettle();
  }
}
