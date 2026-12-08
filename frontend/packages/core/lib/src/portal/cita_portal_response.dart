import 'package:freezed_annotation/freezed_annotation.dart';

import '../citas/cita_response.dart';
import '../citas/hora_de_clinica.dart';

part 'cita_portal_response.freezed.dart';
part 'cita_portal_response.g.dart';

/// Lo que el cliente ve de una cita (`CitaPortalResponse`, POR-002): sin
/// consultorio, veterinario ni datos clínicos. [inicio] y [fin] son la hora de
/// pared de la clínica, como las manda el backend (ver [HoraDeClinica]): para
/// compararlas con la hora actual, pásala por [horaDePared].
@freezed
abstract class CitaPortalResponse with _$CitaPortalResponse {
  const factory CitaPortalResponse({
    required int id,
    required int mascotaId,
    required String mascotaNombre,
    @HoraDeClinica() required DateTime inicio,
    @HoraDeClinica() required DateTime fin,
    required EstadoDeCita estado,

    /// `CONSULTORIO` o `DOMICILIO`; el contrato lo declara como texto libre.
    String? tipo,
    String? motivo,
  }) = _CitaPortalResponse;

  factory CitaPortalResponse.fromJson(Map<String, Object?> json) =>
      _$CitaPortalResponseFromJson(json);
}
