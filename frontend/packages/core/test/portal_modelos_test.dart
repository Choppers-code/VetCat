import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  test('la cita del portal lee el instante UTC y lo pasa a la hora del dispositivo', () {
    final c = CitaPortalResponse.fromJson({
      'id': 1,
      'mascotaId': 9,
      'mascotaNombre': 'Luna',
      'inicio': '2026-12-04T15:30:00Z',
      'fin': '2026-12-04T16:00:00Z',
      'estado': 'NO_ASISTIO',
      'tipo': 'DOMICILIO',
      'motivo': null,
    });

    expect(
      c.inicio.isAtSameMomentAs(DateTime.utc(2026, 12, 4, 15, 30)),
      isTrue,
    );
    expect(c.inicio.isUtc, isFalse);
    expect(c.estado, EstadoDeCita.noAsistio);
    expect(c.tipo, 'DOMICILIO');
    expect(c.motivo, isNull);
  });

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

  test('la solicitud de cancelación lee su estado y el motivo', () {
    final s = SolicitudCancelacionResponse.fromJson({
      'id': 3,
      'citaId': 7,
      'estado': 'PENDIENTE',
      'motivo': 'Surgió un viaje',
    });

    expect(s.citaId, 7);
    expect(s.estado, EstadoDeSolicitud.pendiente);
  });
}
