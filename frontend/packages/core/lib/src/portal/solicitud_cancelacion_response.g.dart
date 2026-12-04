// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'solicitud_cancelacion_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SolicitudCancelacionResponse _$SolicitudCancelacionResponseFromJson(
  Map<String, dynamic> json,
) => _SolicitudCancelacionResponse(
  id: (json['id'] as num).toInt(),
  citaId: (json['citaId'] as num).toInt(),
  estado: $enumDecode(_$EstadoDeSolicitudEnumMap, json['estado']),
  motivo: json['motivo'] as String,
);

Map<String, dynamic> _$SolicitudCancelacionResponseToJson(
  _SolicitudCancelacionResponse instance,
) => <String, dynamic>{
  'id': instance.id,
  'citaId': instance.citaId,
  'estado': _$EstadoDeSolicitudEnumMap[instance.estado]!,
  'motivo': instance.motivo,
};

const _$EstadoDeSolicitudEnumMap = {
  EstadoDeSolicitud.pendiente: 'PENDIENTE',
  EstadoDeSolicitud.aprobada: 'APROBADA',
  EstadoDeSolicitud.rechazada: 'RECHAZADA',
};
