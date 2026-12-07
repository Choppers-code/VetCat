import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vetcat_core/vetcat_core.dart';

import '../sesion/controlador_de_clinica.dart';

/// Solicitud de cancelación pendiente de una cita del veterinario (AGE-009).
class SolicitudDeCancelacion {
  const SolicitudDeCancelacion({
    required this.id,
    required this.motivo,
    required this.cita,
    this.solicitadaEn,
  });

  factory SolicitudDeCancelacion.fromJson(Map<String, Object?> json) =>
      SolicitudDeCancelacion(
        id: json['id']! as int,
        motivo: json['motivo']! as String,
        solicitadaEn: DateTime.tryParse(json['solicitadaEn'] as String? ?? '')
            ?.toLocal(),
        cita: CitaResponse.fromJson(json['cita']! as Map<String, Object?>),
      );

  final int id;
  final String motivo;
  final DateTime? solicitadaEn;
  final CitaResponse cita;
}

/// Llamadas de las solicitudes de cancelación (contrato
/// `docs/api/v1/openapi.yaml`). El backend las limita a las citas del
/// veterinario.
class RepositorioDeCancelaciones {
  RepositorioDeCancelaciones(this._api);

  final ApiCliente _api;

  Future<List<SolicitudDeCancelacion>> pendientes() => _api.obtener(
    '/citas/solicitudes-cancelacion',
    convertir: (d) => [
      for (final e in d! as List<Object?>)
        SolicitudDeCancelacion.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Aprueba la solicitud: la cita pasa a `CANCELADA`.
  Future<void> aprobar(int citaId) => _api.enviar<void>(
    '/citas/$citaId/cancelacion/aprobar',
    convertir: (_) {},
  );

  /// Rechaza la solicitud; el [motivo] es opcional y lo ve el cliente.
  Future<void> rechazar(int citaId, {String motivo = ''}) => _api.enviar<void>(
    '/citas/$citaId/cancelacion/rechazar',
    cuerpo: motivo.isEmpty ? null : {'motivo': motivo},
    convertir: (_) {},
  );
}

final repositorioDeCancelacionesProvider = Provider<RepositorioDeCancelaciones>(
  (ref) => RepositorioDeCancelaciones(ref.watch(apiProvider)),
);

/// Solicitudes pendientes, la cita más próxima primero. Otra clínica no
/// hereda la lista (IDA-003).
final cancelacionesPendientesProvider =
    FutureProvider.autoDispose<List<SolicitudDeCancelacion>>((ref) {
      ref.watch(clinicaIdProvider);
      return ref.watch(repositorioDeCancelacionesProvider).pendientes();
    });
