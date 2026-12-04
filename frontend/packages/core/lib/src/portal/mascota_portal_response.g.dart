// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mascota_portal_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MascotaPortalResponse _$MascotaPortalResponseFromJson(
  Map<String, dynamic> json,
) => _MascotaPortalResponse(
  id: (json['id'] as num).toInt(),
  nombre: json['nombre'] as String,
  especie: $enumDecode(_$EspecieEnumMap, json['especie']),
  raza: json['raza'] as String?,
  fechaNacimiento: json['fechaNacimiento'] == null
      ? null
      : DateTime.parse(json['fechaNacimiento'] as String),
  pesoKg: json['pesoKg'] as num?,
);

Map<String, dynamic> _$MascotaPortalResponseToJson(
  _MascotaPortalResponse instance,
) => <String, dynamic>{
  'id': instance.id,
  'nombre': instance.nombre,
  'especie': _$EspecieEnumMap[instance.especie]!,
  'raza': instance.raza,
  'fechaNacimiento': instance.fechaNacimiento?.toIso8601String(),
  'pesoKg': instance.pesoKg,
};

const _$EspecieEnumMap = {
  Especie.perro: 'PERRO',
  Especie.gato: 'GATO',
  Especie.ave: 'AVE',
  Especie.roedor: 'ROEDOR',
  Especie.reptil: 'REPTIL',
  Especie.otra: 'OTRA',
};
