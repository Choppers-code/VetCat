// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consulta_resumen_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ConsultaResumenResponse _$ConsultaResumenResponseFromJson(
  Map<String, dynamic> json,
) => _ConsultaResumenResponse(
  id: (json['id'] as num).toInt(),
  citaId: (json['citaId'] as num?)?.toInt(),
  abiertaEn: DateTime.parse(json['abiertaEn'] as String),
  veterinarioKeycloakId: json['veterinarioKeycloakId'] as String?,
  motivo: json['motivo'] as String?,
  diagnostico: json['diagnostico'] as String?,
);

Map<String, dynamic> _$ConsultaResumenResponseToJson(
  _ConsultaResumenResponse instance,
) => <String, dynamic>{
  'id': instance.id,
  'citaId': instance.citaId,
  'abiertaEn': instance.abiertaEn.toIso8601String(),
  'veterinarioKeycloakId': instance.veterinarioKeycloakId,
  'motivo': instance.motivo,
  'diagnostico': instance.diagnostico,
};

_ConsultaEscrituraResponse _$ConsultaEscrituraResponseFromJson(
  Map<String, dynamic> json,
) => _ConsultaEscrituraResponse(
  id: (json['id'] as num).toInt(),
  estado: $enumDecode(_$EstadoDeConsultaEnumMap, json['estado']),
  numeroVersion: (json['numeroVersion'] as num?)?.toInt(),
);

Map<String, dynamic> _$ConsultaEscrituraResponseToJson(
  _ConsultaEscrituraResponse instance,
) => <String, dynamic>{
  'id': instance.id,
  'estado': _$EstadoDeConsultaEnumMap[instance.estado]!,
  'numeroVersion': instance.numeroVersion,
};

const _$EstadoDeConsultaEnumMap = {
  EstadoDeConsulta.abierta: 'ABIERTA',
  EstadoDeConsulta.cerrada: 'CERRADA',
};
