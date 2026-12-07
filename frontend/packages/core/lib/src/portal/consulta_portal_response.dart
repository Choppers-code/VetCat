import 'package:freezed_annotation/freezed_annotation.dart';

import '../expediente/consulta_response.dart';

part 'consulta_portal_response.freezed.dart';
part 'consulta_portal_response.g.dart';

/// Fecha de una consulta del portal en la hora de pared de la clínica. El
/// backend la manda con el desplazamiento de la clínica (`...-06:00`); aquí se
/// conservan la fecha y la hora tal como vienen, sin pasarlas a la zona del
/// dispositivo, para que el cliente vea lo mismo que la clínica.
class HoraDePared implements JsonConverter<DateTime, String> {
  const HoraDePared();

  static final _patron = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})');

  @override
  DateTime fromJson(String json) {
    final m = _patron.firstMatch(json);
    if (m == null) return DateTime.parse(json).toLocal();
    int parte(int i) => int.parse(m.group(i)!);
    return DateTime(parte(1), parte(2), parte(3), parte(4), parte(5));
  }

  @override
  String toJson(DateTime object) => object.toIso8601String();
}

/// Resumen de una consulta cerrada para su dueño (`ConsultaPortalResponse`,
/// POR-004): la última versión, sin notas internas ni exploración.
@freezed
abstract class ConsultaPortalResponse with _$ConsultaPortalResponse {
  const factory ConsultaPortalResponse({
    required int id,
    @HoraDePared() required DateTime fecha,
    String? motivo,
    @Default(<String>[]) List<String> diagnosticos,
    @Default(<String>[]) List<String> tratamientos,
    @Default(<MedicamentoResponse>[]) List<MedicamentoResponse> medicamentos,
  }) = _ConsultaPortalResponse;

  factory ConsultaPortalResponse.fromJson(Map<String, Object?> json) =>
      _$ConsultaPortalResponseFromJson(json);
}
