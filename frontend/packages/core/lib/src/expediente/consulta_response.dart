import 'package:freezed_annotation/freezed_annotation.dart';

import 'consulta_resumen_response.dart';

part 'consulta_response.freezed.dart';
part 'consulta_response.g.dart';

/// Medicamento de una versión de la consulta (`MedicamentoResponse`).
@freezed
abstract class MedicamentoResponse with _$MedicamentoResponse {
  const factory MedicamentoResponse({
    required String nombre,
    required String dosis,
    required String frecuencia,
    required String duracion,
    String? indicaciones,
  }) = _MedicamentoResponse;

  factory MedicamentoResponse.fromJson(Map<String, Object?> json) =>
      _$MedicamentoResponseFromJson(json);
}

/// Una versión del contenido clínico (`ConsultaVersionResponse`). Cada guardado
/// crea una nueva: ninguna anterior se modifica (EXP-006).
@freezed
abstract class ConsultaVersionResponse with _$ConsultaVersionResponse {
  const factory ConsultaVersionResponse({
    required int numero,
    String? autorKeycloakId,
    DateTime? creadaEn,
    String? motivo,
    double? pesoKg,
    double? temperaturaC,
    String? anamnesis,
    String? exploracion,
    @Default(<String>[]) List<String> diagnosticos,
    @Default(<String>[]) List<String> tratamientos,
    @Default(<String>[]) List<String> notas,
    @Default(<MedicamentoResponse>[]) List<MedicamentoResponse> medicamentos,
  }) = _ConsultaVersionResponse;

  factory ConsultaVersionResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaVersionResponseFromJson(json);
}

/// Una consulta con su última versión (`GET /consultas/{id}`, EXP-008). Cada
/// lectura queda auditada en el backend. [version] es nula solo si la consulta
/// aún no tiene contenido.
@freezed
abstract class ConsultaResponse with _$ConsultaResponse {
  const factory ConsultaResponse({
    required int id,
    required int mascotaId,
    int? citaId,
    required EstadoDeConsulta estado,

    /// Instantes en UTC; la pantalla los pasa a la hora del dispositivo.
    required DateTime abiertaEn,
    DateTime? cerradaEn,
    ConsultaVersionResponse? version,
  }) = _ConsultaResponse;

  factory ConsultaResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaResponseFromJson(json);
}
