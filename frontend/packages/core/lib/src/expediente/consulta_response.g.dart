// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consulta_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MedicamentoResponse _$MedicamentoResponseFromJson(Map<String, dynamic> json) =>
    _MedicamentoResponse(
      nombre: json['nombre'] as String,
      dosis: json['dosis'] as String,
      frecuencia: json['frecuencia'] as String,
      duracion: json['duracion'] as String,
      indicaciones: json['indicaciones'] as String?,
    );

Map<String, dynamic> _$MedicamentoResponseToJson(
  _MedicamentoResponse instance,
) => <String, dynamic>{
  'nombre': instance.nombre,
  'dosis': instance.dosis,
  'frecuencia': instance.frecuencia,
  'duracion': instance.duracion,
  'indicaciones': instance.indicaciones,
};

_ConsultaVersionResponse _$ConsultaVersionResponseFromJson(
  Map<String, dynamic> json,
) => _ConsultaVersionResponse(
  numero: (json['numero'] as num).toInt(),
  autorKeycloakId: json['autorKeycloakId'] as String?,
  creadaEn: json['creadaEn'] == null
      ? null
      : DateTime.parse(json['creadaEn'] as String),
  motivo: json['motivo'] as String?,
  pesoKg: (json['pesoKg'] as num?)?.toDouble(),
  temperaturaC: (json['temperaturaC'] as num?)?.toDouble(),
  anamnesis: json['anamnesis'] as String?,
  exploracion: json['exploracion'] as String?,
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
  notas:
      (json['notas'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  medicamentos:
      (json['medicamentos'] as List<dynamic>?)
          ?.map((e) => MedicamentoResponse.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <MedicamentoResponse>[],
);

Map<String, dynamic> _$ConsultaVersionResponseToJson(
  _ConsultaVersionResponse instance,
) => <String, dynamic>{
  'numero': instance.numero,
  'autorKeycloakId': instance.autorKeycloakId,
  'creadaEn': instance.creadaEn?.toIso8601String(),
  'motivo': instance.motivo,
  'pesoKg': instance.pesoKg,
  'temperaturaC': instance.temperaturaC,
  'anamnesis': instance.anamnesis,
  'exploracion': instance.exploracion,
  'diagnosticos': instance.diagnosticos,
  'tratamientos': instance.tratamientos,
  'notas': instance.notas,
  'medicamentos': instance.medicamentos,
};

_ConsultaResponse _$ConsultaResponseFromJson(Map<String, dynamic> json) =>
    _ConsultaResponse(
      id: (json['id'] as num).toInt(),
      mascotaId: (json['mascotaId'] as num).toInt(),
      citaId: (json['citaId'] as num?)?.toInt(),
      estado: $enumDecode(_$EstadoDeConsultaEnumMap, json['estado']),
      abiertaEn: DateTime.parse(json['abiertaEn'] as String),
      cerradaEn: json['cerradaEn'] == null
          ? null
          : DateTime.parse(json['cerradaEn'] as String),
      version: json['version'] == null
          ? null
          : ConsultaVersionResponse.fromJson(
              json['version'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$ConsultaResponseToJson(_ConsultaResponse instance) =>
    <String, dynamic>{
      'id': instance.id,
      'mascotaId': instance.mascotaId,
      'citaId': instance.citaId,
      'estado': _$EstadoDeConsultaEnumMap[instance.estado]!,
      'abiertaEn': instance.abiertaEn.toIso8601String(),
      'cerradaEn': instance.cerradaEn?.toIso8601String(),
      'version': instance.version,
    };

const _$EstadoDeConsultaEnumMap = {
  EstadoDeConsulta.abierta: 'ABIERTA',
  EstadoDeConsulta.cerrada: 'CERRADA',
};
