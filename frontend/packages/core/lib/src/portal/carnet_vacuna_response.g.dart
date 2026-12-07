// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'carnet_vacuna_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CarnetVacunaResponse _$CarnetVacunaResponseFromJson(
  Map<String, dynamic> json,
) => _CarnetVacunaResponse(
  vacunaId: (json['vacunaId'] as num).toInt(),
  vacunaNombre: json['vacunaNombre'] as String,
  fechaAplicacion: DateTime.parse(json['fechaAplicacion'] as String),
  proximaDosis: DateTime.parse(json['proximaDosis'] as String),
  vencida: json['vencida'] as bool,
);

Map<String, dynamic> _$CarnetVacunaResponseToJson(
  _CarnetVacunaResponse instance,
) => <String, dynamic>{
  'vacunaId': instance.vacunaId,
  'vacunaNombre': instance.vacunaNombre,
  'fechaAplicacion': instance.fechaAplicacion.toIso8601String(),
  'proximaDosis': instance.proximaDosis.toIso8601String(),
  'vencida': instance.vencida,
};
