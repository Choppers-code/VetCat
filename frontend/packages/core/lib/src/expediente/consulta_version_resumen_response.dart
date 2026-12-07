import 'package:freezed_annotation/freezed_annotation.dart';

part 'consulta_version_resumen_response.freezed.dart';
part 'consulta_version_resumen_response.g.dart';

/// Una versión en la lista de versiones de la consulta
/// (`ConsultaVersionResumenResponse`, EXP-006): número, autor, fecha y qué
/// campos cambiaron, sin el contenido clínico. El detalle se lee aparte.
@freezed
abstract class ConsultaVersionResumenResponse
    with _$ConsultaVersionResumenResponse {
  const factory ConsultaVersionResumenResponse({
    required int numero,
    String? autorKeycloakId,

    /// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
    DateTime? creadaEn,
    @Default(<String>[]) List<String> camposCambiados,
  }) = _ConsultaVersionResumenResponse;

  factory ConsultaVersionResumenResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaVersionResumenResponseFromJson(json);
}
