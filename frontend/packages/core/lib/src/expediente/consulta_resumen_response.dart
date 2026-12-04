import 'package:freezed_annotation/freezed_annotation.dart';

part 'consulta_resumen_response.freezed.dart';
part 'consulta_resumen_response.g.dart';

/// Una consulta en el historial clínico de la mascota
/// (`ConsultaResumenResponse`, EXP-007). Es solo el resumen: el contenido
/// completo se lee aparte, y cada lectura queda auditada en el backend.
@freezed
abstract class ConsultaResumenResponse with _$ConsultaResumenResponse {
  const factory ConsultaResumenResponse({
    required int id,
    int? citaId,

    /// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
    required DateTime abiertaEn,
    String? veterinarioKeycloakId,
    String? motivo,
    String? diagnostico,
  }) = _ConsultaResumenResponse;

  factory ConsultaResumenResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaResumenResponseFromJson(json);
}

/// Respuesta de abrir o guardar una consulta (`ConsultaEscrituraResponse`):
/// no lleva contenido clínico.
@freezed
abstract class ConsultaEscrituraResponse with _$ConsultaEscrituraResponse {
  const factory ConsultaEscrituraResponse({
    required int id,
    required EstadoDeConsulta estado,
    int? numeroVersion,
  }) = _ConsultaEscrituraResponse;

  factory ConsultaEscrituraResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaEscrituraResponseFromJson(json);
}

enum EstadoDeConsulta {
  @JsonValue('ABIERTA')
  abierta,
  @JsonValue('CERRADA')
  cerrada,
}
