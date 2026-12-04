import 'package:freezed_annotation/freezed_annotation.dart';

import 'hora_de_clinica.dart';

part 'cita_response.freezed.dart';
part 'cita_response.g.dart';

/// Dónde se atiende la cita.
enum TipoDeCita {
  @JsonValue('CONSULTORIO')
  consultorio,
  @JsonValue('DOMICILIO')
  domicilio,
}

/// Estado de una cita (AGE-012).
enum EstadoDeCita {
  @JsonValue('PENDIENTE')
  pendiente,
  @JsonValue('CONFIRMADA')
  confirmada,
  @JsonValue('ATENDIDA')
  atendida,
  @JsonValue('NO_ASISTIO')
  noAsistio,
  @JsonValue('CANCELADA')
  cancelada,
}

/// Una cita de la agenda (`GET /citas`, AGE-012). Trae solo identificadores:
/// los nombres de la mascota y del veterinario no vienen en el contrato.
/// [inicio] y [fin] llegan como instante UTC y se leen en la hora del
/// dispositivo (ver [InstanteEnHoraLocal]).
@freezed
abstract class CitaResponse with _$CitaResponse {
  const factory CitaResponse({
    required int id,
    required int mascotaId,
    required int veterinarioId,
    required TipoDeCita tipo,
    int? consultorioId,
    @InstanteEnHoraLocal() required DateTime inicio,
    @InstanteEnHoraLocal() required DateTime fin,
    required EstadoDeCita estado,
    String? motivo,
  }) = _CitaResponse;

  factory CitaResponse.fromJson(Map<String, Object?> json) =>
      _$CitaResponseFromJson(json);
}
