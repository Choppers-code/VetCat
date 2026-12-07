import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Llamadas del expediente clínico (contrato `docs/api/v1/openapi.yaml`).
class RepositorioDeExpediente {
  RepositorioDeExpediente(this._api);

  final ApiCliente _api;

  /// Historial de la mascota, de la más reciente a la más antigua (EXP-007).
  /// Cada lectura queda auditada en el backend.
  Future<Pagina<ConsultaResumenResponse>> historial(
    int mascotaId, {
    int pagina = 0,
  }) => _api.obtenerPagina(
    '/mascotas/$mascotaId/consultas',
    parametros: {'page': pagina, 'size': 20},
    convertir: (e) =>
        ConsultaResumenResponse.fromJson(e! as Map<String, Object?>),
  );

  /// Abre una consulta sin cita para la mascota (EXP-003). Solo veterinario.
  Future<ConsultaEscrituraResponse> abrir(int mascotaId) => _api.enviar(
    '/consultas',
    cuerpo: {'mascotaId': mascotaId},
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Última versión de la consulta (EXP-008). Cada lectura queda auditada.
  Future<ConsultaResponse> consulta(int id) => _api.obtener(
    '/consultas/$id',
    convertir: (d) => ConsultaResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Guarda una versión nueva (EXP-002). 409 si `versionBase` ya no es la última.
  Future<ConsultaEscrituraResponse> guardar(
    int id,
    ConsultaVersionRequest cuerpo,
  ) => _api.actualizar(
    '/consultas/$id',
    cuerpo: cuerpo.toJson(),
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );

  /// Cierra la consulta (EXP-005). 422 sin diagnóstico o tratamiento.
  Future<ConsultaEscrituraResponse> cerrar(int id) => _api.enviar(
    '/consultas/$id/cerrar',
    convertir: (d) =>
        ConsultaEscrituraResponse.fromJson(d! as Map<String, Object?>),
  );
}

final repositorioDeExpedienteProvider = Provider<RepositorioDeExpediente>(
  (ref) => RepositorioDeExpediente(ref.watch(apiProvider)),
);

/// Otra clínica no hereda el historial abierto (IDA-003).
final historialProvider = FutureProvider.autoDispose
    .family<Pagina<ConsultaResumenResponse>, int>((ref, mascotaId) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeExpedienteProvider).historial(mascotaId);
    });

/// La consulta abierta en pantalla. Otra clínica no hereda lo clínico (IDA-003)
/// y al salir de la pantalla no queda nada en memoria.
final consultaProvider = FutureProvider.autoDispose
    .family<ConsultaResponse, int>((ref, id) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeExpedienteProvider).consulta(id);
    });

/// Roles de la persona en la clínica activa.
final rolesProvider = Provider.autoDispose<List<String>>(
  (ref) => switch (ref.watch(clinicaProvider)) {
    EnClinica(:final sesion) => sesion.roles,
    _ => const [],
  },
);
