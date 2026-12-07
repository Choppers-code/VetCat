// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consulta_version_resumen_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ConsultaVersionResumenResponse _$ConsultaVersionResumenResponseFromJson(
  Map<String, dynamic> json,
) => _ConsultaVersionResumenResponse(
  numero: (json['numero'] as num).toInt(),
  autorKeycloakId: json['autorKeycloakId'] as String?,
  creadaEn: json['creadaEn'] == null
      ? null
      : DateTime.parse(json['creadaEn'] as String),
  camposCambiados:
      (json['camposCambiados'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
);

Map<String, dynamic> _$ConsultaVersionResumenResponseToJson(
  _ConsultaVersionResumenResponse instance,
) => <String, dynamic>{
  'numero': instance.numero,
  'autorKeycloakId': instance.autorKeycloakId,
  'creadaEn': instance.creadaEn?.toIso8601String(),
  'camposCambiados': instance.camposCambiados,
};
