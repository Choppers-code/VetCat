import 'package:freezed_annotation/freezed_annotation.dart';

part 'solicitud_cancelacion_response.freezed.dart';
part 'solicitud_cancelacion_response.g.dart';

/// Estado de una solicitud de cancelación (AGE-008, AGE-009).
enum EstadoDeSolicitud {
  @JsonValue('PENDIENTE')
  pendiente,
  @JsonValue('APROBADA')
  aprobada,
  @JsonValue('RECHAZADA')
  rechazada,
}

/// Respuesta de `POST /citas/{id}/solicitud-cancelacion`. Pedir la
/// cancelación no cancela la cita: la decide el veterinario, y repetir la
/// petición devuelve la solicitud pendiente que ya existe.
@freezed
abstract class SolicitudCancelacionResponse
    with _$SolicitudCancelacionResponse {
  const factory SolicitudCancelacionResponse({
    required int id,
    required int citaId,
    required EstadoDeSolicitud estado,
    required String motivo,
  }) = _SolicitudCancelacionResponse;

  factory SolicitudCancelacionResponse.fromJson(Map<String, Object?> json) =>
      _$SolicitudCancelacionResponseFromJson(json);
}
