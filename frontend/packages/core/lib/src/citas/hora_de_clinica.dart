import 'package:freezed_annotation/freezed_annotation.dart';

/// Lee una fecha y hora del backend tal como está escrita: la hora de pared de
/// la clínica. La API las manda ya en la zona de la clínica (con su
/// desplazamiento), y la pantalla no debe pasarlas a la zona del dispositivo.
///
/// El resultado es un `DateTime` en UTC solo para que dos horas se comparen y
/// se resten sin que el calendario del dispositivo intervenga: sus campos
/// (`hour`, `day`…) son los de la clínica.
class HoraDeClinica implements JsonConverter<DateTime, String> {
  const HoraDeClinica();

  static final _formato = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?',
  );

  @override
  DateTime fromJson(String json) {
    final m = _formato.firstMatch(json);
    if (m == null) throw FormatException('Fecha y hora no válida', json);
    int n(int i) => int.parse(m.group(i)!);
    return DateTime.utc(
      n(1),
      n(2),
      n(3),
      n(4),
      n(5),
      m.group(6) == null ? 0 : n(6),
    );
  }

  /// Sin desplazamiento ni fracciones: es la hora de pared de la clínica.
  @override
  String toJson(DateTime object) {
    String d(int n, [int ancho = 2]) => n.toString().padLeft(ancho, '0');
    return '${d(object.year, 4)}-${d(object.month)}-${d(object.day)}'
        'T${d(object.hour)}:${d(object.minute)}:${d(object.second)}';
  }
}
