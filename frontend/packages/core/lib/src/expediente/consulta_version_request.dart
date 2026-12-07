/// Medicamento del cuerpo de `PUT /consultas/{id}` (`MedicamentoRequest`).
class MedicamentoRequest {
  const MedicamentoRequest({
    required this.nombre,
    required this.dosis,
    required this.frecuencia,
    required this.duracion,
    this.indicaciones,
  });

  final String nombre;
  final String dosis;
  final String frecuencia;
  final String duracion;
  final String? indicaciones;

  Map<String, Object?> toJson() => {
    'nombre': nombre,
    'dosis': dosis,
    'frecuencia': frecuencia,
    'duracion': duracion,
    'indicaciones': indicaciones,
  };
}

/// Cuerpo de `PUT /consultas/{id}` (`ConsultaVersionRequest`, EXP-002).
///
/// [versionBase] es la última versión que la persona vio: si otra guardó antes,
/// el backend responde 409 y no se pisa nada.
class ConsultaVersionRequest {
  const ConsultaVersionRequest({
    required this.versionBase,
    this.motivo,
    this.pesoKg,
    this.temperaturaC,
    this.anamnesis,
    this.exploracion,
    this.diagnosticos = const [],
    this.tratamientos = const [],
    this.notas = const [],
    this.medicamentos = const [],
  });

  final int versionBase;
  final String? motivo;
  final double? pesoKg;
  final double? temperaturaC;
  final String? anamnesis;
  final String? exploracion;
  final List<String> diagnosticos;
  final List<String> tratamientos;
  final List<String> notas;
  final List<MedicamentoRequest> medicamentos;

  Map<String, Object?> toJson() => {
    'versionBase': versionBase,
    'motivo': motivo,
    'pesoKg': pesoKg,
    'temperaturaC': temperaturaC,
    'anamnesis': anamnesis,
    'exploracion': exploracion,
    'diagnosticos': diagnosticos,
    'tratamientos': tratamientos,
    'notas': notas,
    'medicamentos': [for (final m in medicamentos) m.toJson()],
  };
}
