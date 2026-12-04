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

/// Roles de la persona en la clínica activa.
final rolesProvider = Provider.autoDispose<List<String>>(
  (ref) => switch (ref.watch(clinicaProvider)) {
    EnClinica(:final sesion) => sesion.roles,
    _ => const [],
  },
);
