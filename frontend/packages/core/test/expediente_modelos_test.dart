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

  test('la consulta lee su última versión con listas y medicamentos', () {
    final c = ConsultaResponse.fromJson({
      'id': 5,
      'mascotaId': 9,
      'citaId': null,
      'estado': 'CERRADA',
      'abiertaEn': '2026-12-03T16:30:00Z',
      'cerradaEn': '2026-12-03T17:10:00Z',
      'version': {
        'numero': 3,
        'autorKeycloakId': 'cedfdb1a-ad66-48ca-a5a4-26a8f784a1d8',
        'creadaEn': '2026-12-03T17:00:00Z',
        'motivo': 'Vómito',
        'pesoKg': 4,
        'temperaturaC': 38.5,
        'diagnosticos': ['Gastritis'],
        'tratamientos': [],
        'notas': ['Volver en una semana'],
        'medicamentos': [
          {
            'nombre': 'Omeprazol',
            'dosis': '5 mg',
            'frecuencia': 'cada 12 h',
            'duracion': '7 días',
            'indicaciones': null,
          },
        ],
      },
    });

    expect(c.estado, EstadoDeConsulta.cerrada);
    expect(c.abiertaEn.isUtc, isTrue);
    expect(c.version!.numero, 3);
    expect(c.version!.pesoKg, 4.0, reason: 'un entero del JSON es un número');
    expect(c.version!.diagnosticos, ['Gastritis']);
    expect(c.version!.tratamientos, isEmpty);
    expect(c.version!.medicamentos.single.indicaciones, isNull);
  });

  test('una consulta sin contenido ni listas se lee con listas vacías', () {
    final c = ConsultaResponse.fromJson({
      'id': 6,
      'mascotaId': 9,
      'estado': 'ABIERTA',
      'abiertaEn': '2026-12-03T16:30:00Z',
      'version': {'numero': 1},
    });

    expect(c.version!.diagnosticos, isEmpty);
    expect(c.version!.medicamentos, isEmpty);
    expect(c.cerradaEn, isNull);
  });

  test('el resumen de versión lee número, fecha y campos cambiados', () {
    final v = ConsultaVersionResumenResponse.fromJson({
      'numero': 3,
      'autorKeycloakId': 'cedfdb1a-ad66-48ca-a5a4-26a8f784a1d8',
      'creadaEn': '2026-12-03T17:00:00Z',
      'camposCambiados': ['motivo', 'medicamentos'],
    });

    expect(v.numero, 3);
    expect(v.creadaEn!.isUtc, isTrue);
    expect(v.camposCambiados, ['motivo', 'medicamentos']);
  });

  test('una versión sin campos cambiados se lee con la lista vacía', () {
    final v = ConsultaVersionResumenResponse.fromJson({'numero': 1});

    expect(v.camposCambiados, isEmpty);
    expect(v.creadaEn, isNull);
  });

  test('guardar una versión manda la base y las listas del contrato', () {
    const cuerpo = ConsultaVersionRequest(
      versionBase: 2,
      motivo: 'Vómito',
      pesoKg: 4.5,
      diagnosticos: ['Gastritis'],
      medicamentos: [
        MedicamentoRequest(
          nombre: 'Omeprazol',
          dosis: '5 mg',
          frecuencia: 'cada 12 h',
          duracion: '7 días',
        ),
      ],
    );

    expect(cuerpo.toJson(), {
      'versionBase': 2,
      'motivo': 'Vómito',
      'pesoKg': 4.5,
      'temperaturaC': null,
      'anamnesis': null,
      'exploracion': null,
      'diagnosticos': ['Gastritis'],
      'tratamientos': <String>[],
      'notas': <String>[],
      'medicamentos': [
        {
          'nombre': 'Omeprazol',
          'dosis': '5 mg',
          'frecuencia': 'cada 12 h',
          'duracion': '7 días',
          'indicaciones': null,
        },
      ],
    });
  });
}
