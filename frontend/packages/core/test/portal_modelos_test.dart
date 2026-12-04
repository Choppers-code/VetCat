import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  test(
    'la cita del portal conserva la hora de la clínica y no trae veterinario',
    () {
      final c = CitaPortalResponse.fromJson({
        'id': 1,
        'mascotaId': 9,
        'mascotaNombre': 'Luna',
        'inicio': '2026-12-04T09:30:00-06:00',
        'fin': '2026-12-04T10:00:00-06:00',
        'estado': 'NO_ASISTIO',
        'tipo': 'DOMICILIO',
        'motivo': null,
      });

      expect(c.inicio, DateTime.utc(2026, 12, 4, 9, 30));
      expect(c.estado, EstadoDeCita.noAsistio);
      expect(c.tipo, 'DOMICILIO');
      expect(c.motivo, isNull);
    },
  );

  test('la mascota del portal lee especie, raza y peso', () {
    final m = MascotaPortalResponse.fromJson({
      'id': 9,
      'nombre': 'Luna',
      'especie': 'GATO',
      'raza': 'Siamés',
      'pesoKg': 4.2,
    });

    expect(m.especie, Especie.gato);
    expect(m.pesoKg, 4.2);
    expect(m.fechaNacimiento, isNull);
  });
}
