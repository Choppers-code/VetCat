import 'dart:async';
import 'dart:typed_data';

import 'package:vetcat_app/features/cliente/modelos_de_pedir_cita.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

const luna = MascotaPortalResponse(
  id: 9,
  nombre: 'Luna',
  especie: Especie.gato,
  raza: 'Siamés',
  pesoKg: 4.2,
);
const toby = MascotaPortalResponse(
  id: 11,
  nombre: 'Toby',
  especie: Especie.ave,
);

class PortalFalso implements RepositorioDelPortal {
  List<MascotaPortalResponse> lista = [luna, toby];
  Object? error;
  List<CitaPortalResponse> citasDe = [];
  final pedidas = <bool>[];
  final cancelaciones = <(int, String)>[];
  Object? errorAlCancelar;
  List<ConsultaPortalResponse> consultasDe = [];
  Object? errorDeConsultas;
  final consultasPedidas = <int>[];

  @override
  Future<List<ConsultaPortalResponse>> consultas(int mascotaId) async {
    consultasPedidas.add(mascotaId);
    if (errorDeConsultas != null) throw errorDeConsultas!;
    return consultasDe;
  }

  /// Recetas en PDF pedidas (EXP-009); [errorDeReceta] hace fallar la
  /// descarga y [esperaDeReceta] la deja a medias.
  final recetasPedidas = <int>[];
  Object? errorDeReceta;
  Completer<void>? esperaDeReceta;

  @override
  Future<Uint8List> receta(int consultaId) async {
    recetasPedidas.add(consultaId);
    await esperaDeReceta?.future;
    if (errorDeReceta != null) throw errorDeReceta!;
    return Uint8List.fromList([37, 80, 68, 70, consultaId]);
  }

  List<CarnetVacunaResponse> carnetDe = [];
  Object? errorDelCarnet;
  final carnetsPedidos = <int>[];

  @override
  Future<List<CarnetVacunaResponse>> carnet(int mascotaId) async {
    carnetsPedidos.add(mascotaId);
    if (errorDelCarnet != null) throw errorDelCarnet!;
    return carnetDe;
  }

  @override
  Future<List<MascotaPortalResponse>> mascotas() async {
    if (error != null) throw error!;
    return lista;
  }

  @override
  Future<List<CitaPortalResponse>> citas({required bool proximas}) async {
    pedidas.add(proximas);
    if (error != null) throw error!;
    return citasDe;
  }

  @override
  Future<MascotaPortalResponse> mascota(int id) async {
    if (error != null) throw error!;
    return lista.firstWhere(
      (m) => m.id == id,
      orElse: () => throw errorDeApi(404, 'No encontrado'),
    );
  }

  /// Bytes de cada comprobante; [errorDelComprobante] hace fallar la
  /// descarga.
  final comprobantesPedidos = <int>[];
  Object? errorDelComprobante;
  Completer<void>? esperaDelComprobante;

  @override
  Future<Uint8List> comprobante(int citaId) async {
    comprobantesPedidos.add(citaId);
    await esperaDelComprobante?.future;
    if (errorDelComprobante != null) throw errorDelComprobante!;
    return Uint8List.fromList([37, 80, 68, 70, citaId]);
  }

  @override
  Future<SolicitudCancelacionResponse> pedirCancelacion(
    int citaId,
    String motivo,
  ) async {
    if (errorAlCancelar != null) throw errorAlCancelar!;
    cancelaciones.add((citaId, motivo));
    return SolicitudCancelacionResponse(
      id: 1,
      citaId: citaId,
      estado: EstadoDeSolicitud.pendiente,
      motivo: motivo,
    );
  }

  List<VeterinarioDelPortal> veterinariosDe = const [
    VeterinarioDelPortal(id: 5, nombre: 'Dra. Ruiz'),
  ];
  Object? errorDeVeterinarios;

  @override
  Future<List<VeterinarioDelPortal>> veterinarios() async {
    if (errorDeVeterinarios != null) throw errorDeVeterinarios!;
    return veterinariosDe;
  }

  List<FranjaDelPortal> franjasDe = [];
  final franjasPedidas = <(String, int, int)>[];

  @override
  Future<List<FranjaDelPortal>> disponibilidad({
    required String fecha,
    required int veterinarioId,
    required int duracionMinutos,
  }) async {
    franjasPedidas.add((fecha, veterinarioId, duracionMinutos));
    return franjasDe;
  }

  final solicitudes = <Map<String, Object?>>[];
  Object? errorAlSolicitar;

  /// Si está, la solicitud espera a que la prueba la complete.
  Completer<void>? esperaAlSolicitar;

  @override
  Future<void> solicitarCita(CitaRequest datos) async {
    solicitudes.add(datos.toJson());
    await esperaAlSolicitar?.future;
    if (errorAlSolicitar != null) throw errorAlSolicitar!;
  }
}

FranjaDelPortal franja(String inicio, String fin, {int consultorioId = 2}) =>
    FranjaDelPortal.fromJson({
      'inicio': inicio,
      'fin': fin,
      'consultorioId': consultorioId,
    });
