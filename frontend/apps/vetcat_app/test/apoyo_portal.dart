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
  List<VeterinarioPortalResponse> veterinariosDe = const [
    VeterinarioPortalResponse(id: 7, nombre: 'Dra. Paz'),
  ];
  Object? errorDeVeterinarios;

  final consultasDeFranjas = <ConsultaDeFranjas>[];
  List<FranjaPortalResponse> franjasDe = [];
  Object? errorDeFranjas;

  final solicitudes = <CitaRequest>[];
  Object? errorAlSolicitar;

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
  Future<List<VeterinarioPortalResponse>> veterinarios() async {
    if (errorDeVeterinarios != null) throw errorDeVeterinarios!;
    return veterinariosDe;
  }

  @override
  Future<List<FranjaPortalResponse>> franjas({
    required String fecha,
    required int veterinarioId,
    int duracionMinutos = 30,
  }) async {
    consultasDeFranjas.add((
      fecha: fecha,
      veterinarioId: veterinarioId,
      duracionMinutos: duracionMinutos,
    ));
    if (errorDeFranjas != null) throw errorDeFranjas!;
    return franjasDe;
  }

  @override
  Future<CitaResponse> solicitarCita(CitaRequest solicitud) async {
    solicitudes.add(solicitud);
    if (errorAlSolicitar != null) throw errorAlSolicitar!;
    final inicio = DateTime.utc(2026, 12, 8, 10);
    citasDe = [
      ...citasDe,
      CitaPortalResponse(
        id: 100,
        mascotaId: solicitud.mascotaId,
        mascotaNombre: 'Luna',
        inicio: inicio,
        fin: inicio.add(const Duration(minutes: 30)),
        estado: EstadoDeCita.pendiente,
        tipo: 'CONSULTORIO',
        motivo: solicitud.motivo,
      ),
    ];
    return CitaResponse(
      id: 100,
      mascotaId: solicitud.mascotaId,
      veterinarioId: solicitud.veterinarioId,
      tipo: TipoDeCita.consultorio,
      consultorioId: solicitud.consultorioId,
      inicio: inicio,
      fin: inicio.add(const Duration(minutes: 30)),
      estado: EstadoDeCita.pendiente,
      motivo: solicitud.motivo,
    );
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
}
