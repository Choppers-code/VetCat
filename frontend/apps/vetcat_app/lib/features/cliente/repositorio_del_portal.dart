import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';
import 'modelos_de_pedir_cita.dart';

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

  /// Comprobante en PDF de una cita propia (AGE-015): clínica, mascota,
  /// veterinario, consultorio, fecha y estado, sin datos clínicos. Una
  /// cancelada llega con la marca. Una cita ajena responde 404.
  Future<Uint8List> comprobante(int citaId) =>
      _api.descargar('/portal/citas/$citaId/comprobante.pdf');

  /// Receta en PDF de una consulta cerrada de una mascota propia (EXP-009),
  /// la misma que entrega el personal. Una consulta ajena responde 404.
  Future<Uint8List> receta(int consultaId) =>
      _api.descargar('/portal/consultas/$consultaId/receta.pdf');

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

  /// Veterinarios activos de la clínica entre los que el cliente elige al
  /// pedir una cita (AGE-017).
  Future<List<VeterinarioDelPortal>> veterinarios() => _api.obtener(
    '/portal/veterinarios',
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        VeterinarioDelPortal.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Horarios libres de un veterinario en [fecha] (`aaaa-mm-dd`), ya sin los
  /// que pasaron; cada uno con el consultorio que le tocaría.
  Future<List<FranjaDelPortal>> disponibilidad({
    required String fecha,
    required int veterinarioId,
    required int duracionMinutos,
  }) => _api.obtener(
    '/portal/disponibilidad',
    parametros: {
      'fecha': fecha,
      'veterinarioId': veterinarioId,
      'duracionMinutos': duracionMinutos,
    },
    convertir: (datos) => [
      for (final e in datos! as List<Object?>)
        FranjaDelPortal.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Pide una cita (AGE-017): nace pendiente y la confirma la clínica. El
  /// backend limita las solicitudes pendientes (AGE-018) y vuelve a comprobar
  /// que la franja siga libre (409).
  Future<void> solicitarCita(CitaRequest datos) => _api.enviar<Object?>(
    '/citas/solicitudes',
    cuerpo: datos.toJson(),
    convertir: (_) => null,
  );
}

/// Otra clínica no hereda la lista (IDA-003).
final veterinariosDelPortalProvider =
    FutureProvider.autoDispose<List<VeterinarioDelPortal>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDelPortalProvider).veterinarios();
    });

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
