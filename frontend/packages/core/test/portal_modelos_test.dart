import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  test('la cita del portal conserva la hora de pared de la clínica (#526)', () {
    // El backend manda la hora de la clínica con su desplazamiento; la app no
    // la convierte a la zona del teléfono. +09:00 no es la zona de ningún
    // equipo de pruebas, así que una conversión se notaría aquí.
    final c = CitaPortalResponse.fromJson({
      'id': 1,
      'mascotaId': 9,
      'mascotaNombre': 'Luna',
      'inicio': '2026-12-04T23:30:00+09:00',
      'fin': '2026-12-05T00:00:00+09:00',
      'estado': 'NO_ASISTIO',
      'tipo': 'DOMICILIO',
      'motivo': null,
    });

    expect(c.inicio, DateTime.utc(2026, 12, 4, 23, 30));
    expect(c.fin, DateTime.utc(2026, 12, 5));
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

  test('la consulta del portal conserva la hora de pared de la clínica', () {
    final c = ConsultaPortalResponse.fromJson({
      'id': 3,
      'fecha': '2026-12-04T23:30:00-06:00',
      'motivo': 'Vómito',
      'diagnosticos': ['Gastritis'],
      'tratamientos': ['Dieta blanda'],
      'medicamentos': [
        {
          'nombre': 'Omeprazol',
          'dosis': '5 mg',
          'frecuencia': 'cada 24 h',
          'duracion': '5 días',
          'indicaciones': null,
        },
      ],
    });

    // Ni UTC ni la zona del dispositivo: el 4 a las 23:30, como en la clínica.
    expect(c.fecha, DateTime(2026, 12, 4, 23, 30));
    expect(c.diagnosticos, ['Gastritis']);
    expect(c.medicamentos.single.nombre, 'Omeprazol');
  });

  test('la consulta del portal sin listas ni motivo no falla', () {
    final c = ConsultaPortalResponse.fromJson({
      'id': 4,
      'fecha': '2026-12-01T09:00:00Z',
    });

    expect(c.fecha, DateTime(2026, 12, 1, 9));
    expect(c.motivo, isNull);
    expect(c.diagnosticos, isEmpty);
    expect(c.medicamentos, isEmpty);
  });

  test('el carnet del portal lee las fechas y la marca de vencida', () {
    final c = CarnetVacunaResponse.fromJson({
      'vacunaId': 3,
      'vacunaNombre': 'Rabia',
      'fechaAplicacion': '2026-01-10',
      'proximaDosis': '2026-12-01',
      'vencida': true,
    });

    expect(c.vacunaId, 3);
    expect(c.vacunaNombre, 'Rabia');
    expect(c.fechaAplicacion, DateTime(2026, 1, 10));
    expect(c.proximaDosis, DateTime(2026, 12, 1));
    expect(c.vencida, isTrue);
  });

  test(
    'la franja del portal conserva la hora y el consultorio del backend',
    () {
      final f = FranjaPortalResponse.fromJson({
        'inicio': '2026-12-04T23:30:00+09:00',
        'fin': '2026-12-05T00:00:00+09:00',
        'consultorioId': 4,
      });

      // La hora de pared tal como llegó, sin convertirla a la zona del equipo.
      expect(f.inicio, DateTime.utc(2026, 12, 4, 23, 30));
      expect(f.fin, DateTime.utc(2026, 12, 5));
      expect(f.consultorioId, 4);
      // El texto se reenvía intacto en la solicitud.
      expect(f.inicioTexto, '2026-12-04T23:30:00+09:00');
    },
  );

  test('el veterinario del portal usa su nombre o el id', () {
    final v = VeterinarioPortalResponse.fromJson({
      'id': 7,
      'nombre': 'Dra. Paz',
    });
    expect(v.id, 7);
    expect(v.etiqueta, 'Dra. Paz');

    final sinNombre = VeterinarioPortalResponse.fromJson({
      'id': 8,
      'nombre': null,
    });
    expect(sinNombre.etiqueta, 'Veterinario 8');
  });
}
