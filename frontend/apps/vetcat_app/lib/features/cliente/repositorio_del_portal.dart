import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas del portal del cliente (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDelPortal {
  RepositorioDelPortal(this._api);

  final ApiCliente _api;

  /// Mascotas activas vinculadas a la cuenta (POR-001). Lista vacía si la
  /// cuenta aún no está vinculada.
  Future<List<MascotaPortalResponse>> mascotas() => _api.obtener(
    '/portal/mascotas',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        MascotaPortalResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Una mascota propia; la propiedad se comprueba en el backend en cada
  /// petición y una ajena responde 404.
  Future<MascotaPortalResponse> mascota(int id) => _api.obtener(
    '/portal/mascotas/$id',
    convertir: (datos) =>
        MascotaPortalResponse.fromJson(datos! as Map<String, Object?>),
  );

  /// Consultas cerradas de una mascota propia, de la más reciente a la más
  /// antigua (POR-004). Cada lectura queda auditada en el backend; una mascota
  /// ajena responde 404.
  Future<List<ConsultaPortalResponse>> consultas(int mascotaId) => _api.obtener(
    '/portal/mascotas/$mascotaId/consultas',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        ConsultaPortalResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Carnet de vacunación de una mascota propia (POR-003): vacuna, fecha de
  /// aplicación y próxima dosis, sin lote ni aplicador. Una mascota ajena
  /// responde 404.
  Future<List<CarnetVacunaResponse>> carnet(int mascotaId) => _api.obtener(
    '/portal/mascotas/$mascotaId/vacunas',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        CarnetVacunaResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Citas del cliente (POR-002). Con [proximas], solo las pendientes o
  /// confirmadas que empiezan desde ahora; si no, todas, de la más reciente a
  /// la más antigua.
  Future<List<CitaPortalResponse>> citas({required bool proximas}) =>
      _api.obtener(
        '/portal/citas',
        parametros: {'proximas': proximas},
        convertir: (datos) => [
          for (final e in datos! as List<Object?>)
            CitaPortalResponse.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Veterinarios activos que el cliente puede elegir (AGE-017). Solo id y
  /// nombre, de la clínica del token.
  Future<List<VeterinarioPortalResponse>> veterinarios() => _api.obtener(
    '/portal/veterinarios',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        VeterinarioPortalResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Franjas libres de un veterinario en un día (AGE-017). [fecha] es
  /// `aaaa-mm-dd`; cada franja trae el consultorio libre que asignó el
  /// backend. La hora no se convierte: se manda tal cual al pedir la cita.
  Future<List<FranjaPortalResponse>> franjas({
    required String fecha,
    required int veterinarioId,
    int duracionMinutos = 30,
  }) => _api.obtener(
    '/portal/disponibilidad',
    parametros: {
      'fecha': fecha,
      'veterinarioId': veterinarioId,
      'duracionMinutos': duracionMinutos,
    },
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        FranjaPortalResponse.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Pide una cita (AGE-017). Nace PENDIENTE y el backend la rechaza con 422
  /// si el cliente ya tiene 3 pendientes (AGE-018) o el plan no trae el
  /// portal, y con 409 si otra persona tomó la franja.
  Future<CitaResponse> solicitarCita(CitaRequest solicitud) => _api.enviar(
    '/citas/solicitudes',
    cuerpo: solicitud.toJson(),
    convertir: (datos) => CitaResponse.fromJson(datos! as Map<String, Object?>),
  );

  /// Pide cancelar una cita propia (AGE-008). No la cancela: la decide el
  /// veterinario. El backend exige 5 horas de anticipación (422) y repetir la
  /// petición devuelve la solicitud pendiente que ya existe.
  Future<SolicitudCancelacionResponse> pedirCancelacion(
    int citaId,
    String motivo,
  ) => _api.enviar(
    '/citas/$citaId/solicitud-cancelacion',
    cuerpo: {'motivo': motivo},
    convertir: (datos) =>
        SolicitudCancelacionResponse.fromJson(datos! as Map<String, Object?>),
  );
}

final repositorioDelPortalProvider = Provider<RepositorioDelPortal>(
  (ref) => RepositorioDelPortal(ref.watch(apiProvider)),
);

/// Otra clínica o cuenta no hereda la lista (IDA-003).
final misMascotasProvider =
    FutureProvider.autoDispose<List<MascotaPortalResponse>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).mascotas();
    });

final miMascotaProvider = FutureProvider.autoDispose
    .family<MascotaPortalResponse, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).mascota(id);
    });

final misCitasProvider = FutureProvider.autoDispose
    .family<List<CitaPortalResponse>, bool>((ref, proximas) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).citas(proximas: proximas);
    });

/// Nada clínico se guarda en el dispositivo: se pide cada vez y otra clínica o
/// cuenta no hereda la lista (IDA-003).
final consultasDeMiMascotaProvider = FutureProvider.autoDispose
    .family<List<ConsultaPortalResponse>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).consultas(mascotaId);
    });

/// El carnet tampoco se guarda: se pide al abrir la ficha y otra clínica no
/// hereda lo anterior (IDA-003).
final carnetDeMiMascotaProvider = FutureProvider.autoDispose
    .family<List<CarnetVacunaResponse>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).carnet(mascotaId);
    });

/// Veterinarios del portal. Otra clínica no hereda la lista (IDA-003).
final veterinariosDelPortalProvider =
    FutureProvider.autoDispose<List<VeterinarioPortalResponse>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).veterinarios();
    });

/// Clave de una consulta de franjas: día (`aaaa-mm-dd`), veterinario y
/// duración en minutos.
typedef ConsultaDeFranjas = ({
  String fecha,
  int veterinarioId,
  int duracionMinutos,
});

/// Franjas libres del día para ese veterinario. Cambiar la fecha o el
/// veterinario pide otras, y otra clínica no hereda las de la anterior
/// (IDA-003).
final franjasDelPortalProvider = FutureProvider.autoDispose
    .family<List<FranjaPortalResponse>, ConsultaDeFranjas>((ref, consulta) {
      ref.watch(clinicaIdProvider);
      return ref
          .watch(repositorioDelPortalProvider)
          .franjas(
            fecha: consulta.fecha,
            veterinarioId: consulta.veterinarioId,
            duracionMinutos: consulta.duracionMinutos,
          );
    });
