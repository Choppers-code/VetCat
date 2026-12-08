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

/// Una cita (`GET /citas`, AGE-012; también la respuesta de `POST /citas`).
/// Los nombres solo vienen cuando el endpoint los resuelve (la agenda y la
/// bandeja de cancelaciones), por eso son opcionales: sin ellos se muestran
/// los identificadores.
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

    /// Dirección de la visita cuando [tipo] es domicilio.
    String? direccion,
    @InstanteEnHoraLocal() required DateTime inicio,
    @InstanteEnHoraLocal() required DateTime fin,
    required EstadoDeCita estado,
    String? motivo,
    String? mascotaNombre,
    String? propietarioNombre,
    String? consultorioNombre,
    String? veterinarioNombre,

    /// Identidad del veterinario; viene cuando el endpoint resuelve la agenda.
    /// Sirve para saber si la cita es del usuario, no para autorizar nada.
    String? veterinarioKeycloakId,
  }) = _CitaResponse;

  factory CitaResponse.fromJson(Map<String, Object?> json) =>
      _$CitaResponseFromJson(json);
}

/// Textos para mostrar una cita, con respaldo cuando faltan los nombres.
extension EtiquetasDeCita on CitaResponse {
  String get mascotaEtiqueta => mascotaNombre ?? 'Mascota $mascotaId';

  String get lugarEtiqueta => tipo == TipoDeCita.domicilio
      ? 'A domicilio'
      : consultorioNombre ?? 'Consultorio';

  String get veterinarioEtiqueta =>
      veterinarioNombre ?? 'Veterinario $veterinarioId';
}
