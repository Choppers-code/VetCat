import 'package:freezed_annotation/freezed_annotation.dart';

import '../propietarios/mascota_response.dart';

part 'mascota_portal_response.freezed.dart';
part 'mascota_portal_response.g.dart';

/// Mascota vista por su dueño en el portal (`MascotaPortalResponse`, POR-001).
/// Nunca trae datos clínicos ni notas.
@freezed
abstract class MascotaPortalResponse with _$MascotaPortalResponse {
  const factory MascotaPortalResponse({
    required int id,
    required String nombre,
    required Especie especie,
    String? raza,
    DateTime? fechaNacimiento,
    num? pesoKg,
  }) = _MascotaPortalResponse;

  factory MascotaPortalResponse.fromJson(Map<String, Object?> json) =>
      _$MascotaPortalResponseFromJson(json);
}
