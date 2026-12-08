// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cita_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CitaResponse _$CitaResponseFromJson(Map<String, dynamic> json) =>
    _CitaResponse(
      id: (json['id'] as num).toInt(),
      mascotaId: (json['mascotaId'] as num).toInt(),
      veterinarioId: (json['veterinarioId'] as num).toInt(),
      tipo: $enumDecode(_$TipoDeCitaEnumMap, json['tipo']),
      consultorioId: (json['consultorioId'] as num?)?.toInt(),
      direccion: json['direccion'] as String?,
      inicio: const InstanteEnHoraLocal().fromJson(json['inicio'] as String),
      fin: const InstanteEnHoraLocal().fromJson(json['fin'] as String),
      estado: $enumDecode(_$EstadoDeCitaEnumMap, json['estado']),
      motivo: json['motivo'] as String?,
      mascotaNombre: json['mascotaNombre'] as String?,
      propietarioNombre: json['propietarioNombre'] as String?,
      consultorioNombre: json['consultorioNombre'] as String?,
      veterinarioNombre: json['veterinarioNombre'] as String?,
      veterinarioKeycloakId: json['veterinarioKeycloakId'] as String?,
    );

Map<String, dynamic> _$CitaResponseToJson(_CitaResponse instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mascotaId': instance.mascotaId,
      'veterinarioId': instance.veterinarioId,
      'tipo': _$TipoDeCitaEnumMap[instance.tipo]!,
      'consultorioId': instance.consultorioId,
      'direccion': instance.direccion,
      'inicio': const InstanteEnHoraLocal().toJson(instance.inicio),
      'fin': const InstanteEnHoraLocal().toJson(instance.fin),
      'estado': _$EstadoDeCitaEnumMap[instance.estado]!,
      'motivo': instance.motivo,
      'mascotaNombre': instance.mascotaNombre,
      'propietarioNombre': instance.propietarioNombre,
      'consultorioNombre': instance.consultorioNombre,
      'veterinarioNombre': instance.veterinarioNombre,
      'veterinarioKeycloakId': instance.veterinarioKeycloakId,
    };

const _$TipoDeCitaEnumMap = {
  TipoDeCita.consultorio: 'CONSULTORIO',
  TipoDeCita.domicilio: 'DOMICILIO',
};

const _$EstadoDeCitaEnumMap = {
  EstadoDeCita.pendiente: 'PENDIENTE',
  EstadoDeCita.confirmada: 'CONFIRMADA',
  EstadoDeCita.atendida: 'ATENDIDA',
  EstadoDeCita.noAsistio: 'NO_ASISTIO',
  EstadoDeCita.cancelada: 'CANCELADA',
};
