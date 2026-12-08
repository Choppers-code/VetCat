import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_core/vetcat_core.dart';

void main() {
  _pruebasDeCitaRequest();
  const hora = HoraDeClinica();

  group('HoraDeClinica', () {
    test('conserva la hora de pared sin pasarla a la zona del dispositivo', () {
      final h = hora.fromJson('2026-12-03T09:30:00-06:00');

      expect(h.hour, 9);
      expect(h.minute, 30);
      expect(h.day, 3);
    });

    test('una hora con Z o con fracciones se lee igual', () {
      expect(hora.fromJson('2026-12-03T23:59:00Z').hour, 23);
      expect(hora.fromJson('2026-12-03T08:05:00.123+01:00').minute, 5);
    });

    test('sin segundos también se entiende', () {
      expect(hora.fromJson('2026-12-03T08:05').second, 0);
    });

    test('un texto que no es fecha falla con un error claro', () {
      expect(() => hora.fromJson('ayer'), throwsFormatException);
    });

    test('al escribirla no agrega desplazamiento', () {
      expect(
        hora.toJson(DateTime.utc(2026, 12, 3, 9, 30)),
        '2026-12-03T09:30:00',
      );
    });
  });

  group('CitaResponse', () {
    test('lee la cita del contrato con su estado y su tipo', () {
      final c = CitaResponse.fromJson({
        'id': 7,
        'mascotaId': 3,
        'veterinarioId': 2,
        'tipo': 'CONSULTORIO',
        'consultorioId': 1,
        'inicio': '2026-12-03T15:00:00Z',
        'fin': '2026-12-03T15:30:00Z',
        'estado': 'NO_ASISTIO',
        'motivo': 'Vacuna',
      });

      expect(c.tipo, TipoDeCita.consultorio);
      expect(c.estado, EstadoDeCita.noAsistio);
      // El instante se lee en la hora del dispositivo, como hora de pared.
      final local = DateTime.utc(2026, 12, 3, 15).toLocal();
      expect(c.inicio.hour, local.hour);
      expect(c.inicio.isUtc, isTrue);
      expect(c.fin.difference(c.inicio), const Duration(minutes: 30));
      expect(c.motivo, 'Vacuna');
    });

    test('lee los nombres del listado de la agenda y son opcionales', () {
      final base = {
        'id': 9,
        'mascotaId': 3,
        'veterinarioId': 2,
        'tipo': 'CONSULTORIO',
        'consultorioId': 1,
        'inicio': '2026-12-03T15:00:00Z',
        'fin': '2026-12-03T15:30:00Z',
        'estado': 'PENDIENTE',
      };
      final sin = CitaResponse.fromJson(base);
      expect(sin.mascotaEtiqueta, 'Mascota 3');
      expect(sin.lugarEtiqueta, 'Consultorio');
      expect(sin.veterinarioEtiqueta, 'Veterinario 2');

      final con = CitaResponse.fromJson({
        ...base,
        'mascotaNombre': 'Luna',
        'propietarioNombre': 'Ana Torres',
        'consultorioNombre': 'Consultorio 1',
        'veterinarioNombre': 'Dra. Ana',
      });
      expect(con.mascotaEtiqueta, 'Luna');
      expect(con.propietarioNombre, 'Ana Torres');
      expect(con.lugarEtiqueta, 'Consultorio 1');
      expect(con.veterinarioEtiqueta, 'Dra. Ana');
    });

    test('una cita a domicilio no trae consultorio ni motivo', () {
      final c = CitaResponse.fromJson({
        'id': 8,
        'mascotaId': 3,
        'veterinarioId': 2,
        'tipo': 'DOMICILIO',
        'consultorioId': null,
        'inicio': '2026-12-03T16:00:00Z',
        'fin': '2026-12-03T16:30:00Z',
        'estado': 'PENDIENTE',
      });

      expect(c.tipo, TipoDeCita.domicilio);
      expect(c.consultorioId, isNull);
      expect(c.motivo, isNull);
    });
  });
}

void _pruebasDeCitaRequest() {
  group('formulario de cita (#198)', () {
    test('la franja conserva el texto con desplazamiento para el POST', () {
      final f = FranjaDisponible.fromJson({
        'inicio': '2026-12-04T09:30:00-06:00',
        'fin': '2026-12-04T10:00:00-06:00',
      });

      expect(f.inicioTexto, '2026-12-04T09:30:00-06:00');
      expect(f.inicio, DateTime.utc(2026, 12, 4, 9, 30));
      expect(f.fin, DateTime.utc(2026, 12, 4, 10));
    });

    test('la petición omite lo que no se llenó', () {
      const r = CitaRequest(
        mascotaId: 3,
        veterinarioId: 2,
        inicio: '2026-12-04T09:30:00-06:00',
        duracionMinutos: 30,
        consultorioId: 1,
      );

      expect(r.toJson(), {
        'mascotaId': 3,
        'veterinarioId': 2,
        'tipo': 'CONSULTORIO',
        'consultorioId': 1,
        'inicio': '2026-12-04T09:30:00-06:00',
        'duracionMinutos': 30,
      });
    });

    test('consultorio y veterinario se leen del JSON', () {
      expect(
        ConsultorioResponse.fromJson({
          'id': 1,
          'nombre': 'Sala',
          'activo': true,
        }).nombre,
        'Sala',
      );
      final v = VeterinarioResponse.fromJson({
        'id': 7,
        'keycloakId': 'abc',
        'nombre': 'Dra. Ana',
      });
      expect(v.id, 7);
      expect(v.nombre, 'Dra. Ana');
      expect(
        VeterinarioResponse.fromJson({'id': 7, 'keycloakId': 'abc'}).nombre,
        isNull,
      );
    });
  });

  group('horaDePared', () {
    test('conserva los campos y los etiqueta como UTC', () {
      final ahora = DateTime(2026, 12, 7, 10, 15, 30);

      final pared = horaDePared(ahora);

      expect(pared.isUtc, isTrue);
      expect(pared, DateTime.utc(2026, 12, 7, 10, 15, 30));
    });

    test('se compara con la hora de una cita sin el desplazamiento', () {
      final inicio = const InstanteEnHoraLocal().fromJson(
        DateTime(2026, 12, 7, 10, 30).toUtc().toIso8601String(),
      );

      final ahora = horaDePared(DateTime(2026, 12, 7, 10));

      expect(inicio.isAfter(ahora), isTrue);
      expect(inicio.difference(ahora), const Duration(minutes: 30));
    });
  });
}
