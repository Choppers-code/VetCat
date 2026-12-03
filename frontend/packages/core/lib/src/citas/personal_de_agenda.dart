/// Consultorio de la clínica (`GET /consultorios`).
class ConsultorioResponse {
  const ConsultorioResponse({
    required this.id,
    required this.nombre,
    required this.activo,
  });

  factory ConsultorioResponse.fromJson(Map<String, Object?> json) =>
      ConsultorioResponse(
        id: (json['id']! as num).toInt(),
        nombre: json['nombre']! as String,
        activo: json['activo']! as bool,
      );

  final int id;
  final String nombre;
  final bool activo;
}

/// Veterinario activo de la clínica, para el selector de la cita.
///
/// **Supuesto**: `GET /veterinarios` figura en el issue #340 pero no en
/// `docs/api/v1/openapi.yaml`; la forma `{id, nombre}` es la que pide el issue
/// y hay que confirmarla cuando se publique el contrato.
class VeterinarioResponse {
  const VeterinarioResponse({required this.id, required this.nombre});

  factory VeterinarioResponse.fromJson(Map<String, Object?> json) =>
      VeterinarioResponse(
        id: (json['id']! as num).toInt(),
        nombre: json['nombre']! as String,
      );

  final int id;
  final String nombre;
}
