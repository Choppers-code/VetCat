// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mascota_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MascotaResponse _$MascotaResponseFromJson(Map<String, dynamic> json) =>
    _MascotaResponse(
      id: (json['id'] as num).toInt(),
      propietarioId: (json['propietarioId'] as num).toInt(),
      nombre: json['nombre'] as String,
      especie: $enumDecode(_$EspecieEnumMap, json['especie']),
      activo: json['activo'] as bool,
      raza: json['raza'] as String?,
      sexo: $enumDecodeNullable(_$SexoEnumMap, json['sexo']),
      fechaNacimiento: json['fechaNacimiento'] == null
          ? null
          : DateTime.parse(json['fechaNacimiento'] as String),
      pesoKg: json['pesoKg'] as num?,
      notas: json['notas'] as String?,
    );

Map<String, dynamic> _$MascotaResponseToJson(_MascotaResponse instance) =>
    <String, dynamic>{
      'id': instance.id,
      'propietarioId': instance.propietarioId,
      'nombre': instance.nombre,
      'especie': _$EspecieEnumMap[instance.especie]!,
      'activo': instance.activo,
      'raza': instance.raza,
      'sexo': _$SexoEnumMap[instance.sexo],
      'fechaNacimiento': instance.fechaNacimiento?.toIso8601String(),
      'pesoKg': instance.pesoKg,
      'notas': instance.notas,
    };

const _$EspecieEnumMap = {
  Especie.perro: 'PERRO',
  Especie.gato: 'GATO',
  Especie.ave: 'AVE',
  Especie.roedor: 'ROEDOR',
  Especie.reptil: 'REPTIL',
  Especie.otra: 'OTRA',
};

const _$SexoEnumMap = {
  Sexo.macho: 'MACHO',
  Sexo.hembra: 'HEMBRA',
  Sexo.desconocido: 'DESCONOCIDO',
};
