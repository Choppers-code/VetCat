import 'package:freezed_annotation/freezed_annotation.dart';

part 'carnet_vacuna_response.freezed.dart';
part 'carnet_vacuna_response.g.dart';

/// Una dosis del carnet del cliente (`CarnetVacunaResponse`, POR-003): vacuna,
/// fecha de aplicación y próxima dosis. Sin lote, sin aplicador y sin datos
/// clínicos.
@freezed
abstract class CarnetVacunaResponse with _$CarnetVacunaResponse {
  const factory CarnetVacunaResponse({
    required int vacunaId,
    required String vacunaNombre,
    required DateTime fechaAplicacion,
    required DateTime proximaDosis,
    required bool vencida,
  }) = _CarnetVacunaResponse;

  factory CarnetVacunaResponse.fromJson(Map<String, Object?> json) =>
      _$CarnetVacunaResponseFromJson(json);
}
