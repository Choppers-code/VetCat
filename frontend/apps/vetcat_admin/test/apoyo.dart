import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/modelos_de_plan.dart';
import 'package:vetcat_admin/datos/modelos_de_plataforma.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/datos/repositorio_de_configuracion.dart';
import 'package:vetcat_admin/datos/repositorio_de_plan_de_clinica.dart';
import 'package:vetcat_admin/datos/repositorio_de_plataforma.dart';
import 'package:vetcat_admin/datos/repositorio_de_sesion.dart';
import 'package:vetcat_admin/datos/selector_de_archivos.dart';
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
  SesionOidc? alProcesar;
  Object? errorAlProcesar;
  int inicios = 0;

  @override
  Future<SesionOidc?> iniciar() async {
    inicios++;
    return null;
  }

  @override
  Future<SesionOidc?> procesarCallback() async {
    if (errorAlProcesar != null) throw errorAlProcesar!;
    return alProcesar;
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
  Uint8List? logoActual;
  Object? errorDelLogo;
  final List<(int, String)> logosSubidos = [];
  int logosQuitados = 0;

  @override
  Future<Uint8List?> logo() async {
    if (errorDelLogo != null) throw errorDelLogo!;
    return logoActual;
  }

  @override
  Future<void> subirLogo(Uint8List bytes, {required String tipo}) async {
    logosSubidos.add((bytes.length, tipo));
    if (errorDelLogo != null) throw errorDelLogo!;
    logoActual = bytes;
  }

  @override
  Future<void> quitarLogo() async {
    logosQuitados++;
    if (errorDelLogo != null) throw errorDelLogo!;
    logoActual = null;
  }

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
}

/// Selector de archivos sin navegador: entrega lo que la prueba prepare.
class SelectorDeArchivosFalso implements SelectorDeArchivos {
  ArchivoElegido? siguiente;
  final List<String> aceptados = [];

  @override
  Future<ArchivoElegido?> elegir({required String acepta}) async {
    aceptados.add(acepta);
    return siguiente;
  }
}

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

/// Todo lo que una prueba necesita, ya conectado y sin red.
class Entorno {
  final auth = AutenticadorFalso();
  final sesiones = RepositorioDeSesionFalso();
  final plataforma = RepositorioDePlataformaFalso();
  final plan = RepositorioDePlanDeClinicaFalso();
  final configuracion = RepositorioDeConfiguracionFalso();
  final archivos = SelectorDeArchivosFalso();

  List<Override> get overrides => [
    autenticadorProvider.overrideWithValue(auth),
    repositorioDeSesionProvider.overrideWithValue(sesiones),
    repositorioDePlataformaProvider.overrideWithValue(plataforma),
    repositorioDePlanDeClinicaProvider.overrideWithValue(plan),
    repositorioDeConfiguracionProvider.overrideWithValue(configuracion),
    selectorDeArchivosProvider.overrideWithValue(archivos),
  ];

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const VetcatAdmin()),
    );
    await tester.pumpAndSettle();
  }
}
