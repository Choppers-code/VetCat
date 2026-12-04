import 'package:freezed_annotation/freezed_annotation.dart';

import '../citas/cita_response.dart';

part 'cita_portal_response.freezed.dart';
part 'cita_portal_response.g.dart';

/// Fecha y hora de una cita del portal. El backend la manda como instante en
/// UTC (`...Z`), no en la zona de la clínica, y el contrato no dice la zona;
/// la pantalla la muestra en la hora del dispositivo. Si el backend pasa a
/// mandar el desplazamiento de la clínica, esto sigue siendo correcto para
/// quien está en la zona de su clínica.
class InstanteLocal implements JsonConverter<DateTime, String> {
  const InstanteLocal();

  @override
  DateTime fromJson(String json) => DateTime.parse(json).toLocal();

  @override
  String toJson(DateTime object) => object.toUtc().toIso8601String();
}

/// Lo que el cliente ve de una cita (`CitaPortalResponse`, POR-002): sin
/// consultorio, veterinario ni datos clínicos. [inicio] y [fin] van en la hora
/// del dispositivo (ver [InstanteLocal]).
@freezed
abstract class CitaPortalResponse with _$CitaPortalResponse {
  const factory CitaPortalResponse({
    required int id,
    required int mascotaId,
    required String mascotaNombre,
    @InstanteLocal() required DateTime inicio,
    @InstanteLocal() required DateTime fin,
    required EstadoDeCita estado,

    /// `CONSULTORIO` o `DOMICILIO`; el contrato lo declara como texto libre.
    String? tipo,
    String? motivo,
  }) = _CitaPortalResponse;

  factory CitaPortalResponse.fromJson(Map<String, Object?> json) =>
      _$CitaPortalResponseFromJson(json);
}
