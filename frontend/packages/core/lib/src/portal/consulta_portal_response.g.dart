// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consulta_portal_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ConsultaPortalResponse _$ConsultaPortalResponseFromJson(
  Map<String, dynamic> json,
) => _ConsultaPortalResponse(
  id: (json['id'] as num).toInt(),
  fecha: const HoraDePared().fromJson(json['fecha'] as String),
  motivo: json['motivo'] as String?,
  diagnosticos:
      (json['diagnosticos'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  tratamientos:
      (json['tratamientos'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  medicamentos:
      (json['medicamentos'] as List<dynamic>?)
          ?.map((e) => MedicamentoResponse.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <MedicamentoResponse>[],
);

Map<String, dynamic> _$ConsultaPortalResponseToJson(
  _ConsultaPortalResponse instance,
) => <String, dynamic>{
  'id': instance.id,
  'fecha': const HoraDePared().toJson(instance.fecha),
  'motivo': instance.motivo,
  'diagnosticos': instance.diagnosticos,
  'tratamientos': instance.tratamientos,
  'medicamentos': instance.medicamentos,
};
