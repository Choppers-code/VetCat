import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  test('el resumen de consulta lee el instante UTC y tolera nulos', () {
    final c = ConsultaResumenResponse.fromJson({
      'id': 4,
      'citaId': null,
      'abiertaEn': '2026-12-03T16:30:00Z',
      'veterinarioKeycloakId': 'cedfdb1a-ad66-48ca-a5a4-26a8f784a1d8',
      'motivo': null,
      'diagnostico': 'Gastritis',
    });

    expect(
      c.abiertaEn.isAtSameMomentAs(DateTime.utc(2026, 12, 3, 16, 30)),
      isTrue,
    );
    expect(c.citaId, isNull);
    expect(c.motivo, isNull);
    expect(c.diagnostico, 'Gastritis');
  });

  test('la escritura de consulta lee estado y versión', () {
    final r = ConsultaEscrituraResponse.fromJson({
      'id': 4,
      'estado': 'ABIERTA',
      'numeroVersion': 1,
    });

    expect(r.estado, EstadoDeConsulta.abierta);
    expect(r.numeroVersion, 1);
  });
}
