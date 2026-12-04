// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cita_portal_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CitaPortalResponse _$CitaPortalResponseFromJson(Map<String, dynamic> json) =>
    _CitaPortalResponse(
      id: (json['id'] as num).toInt(),
      mascotaId: (json['mascotaId'] as num).toInt(),
      mascotaNombre: json['mascotaNombre'] as String,
      inicio: const InstanteLocal().fromJson(json['inicio'] as String),
      fin: const InstanteLocal().fromJson(json['fin'] as String),
      estado: $enumDecode(_$EstadoDeCitaEnumMap, json['estado']),
      tipo: json['tipo'] as String?,
      motivo: json['motivo'] as String?,
    );

Map<String, dynamic> _$CitaPortalResponseToJson(_CitaPortalResponse instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mascotaId': instance.mascotaId,
      'mascotaNombre': instance.mascotaNombre,
      'inicio': const InstanteLocal().toJson(instance.inicio),
      'fin': const InstanteLocal().toJson(instance.fin),
      'estado': _$EstadoDeCitaEnumMap[instance.estado]!,
      'tipo': instance.tipo,
      'motivo': instance.motivo,
    };

const _$EstadoDeCitaEnumMap = {
  EstadoDeCita.pendiente: 'PENDIENTE',
  EstadoDeCita.confirmada: 'CONFIRMADA',
  EstadoDeCita.atendida: 'ATENDIDA',
  EstadoDeCita.noAsistio: 'NO_ASISTIO',
  EstadoDeCita.cancelada: 'CANCELADA',
};
