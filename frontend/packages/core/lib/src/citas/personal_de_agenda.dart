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

/// Veterinario activo de la clínica (`GET /veterinarios`). [nombre] puede
/// faltar en membresías anteriores a V12; la pantalla muestra entonces
/// «Veterinario N».
class VeterinarioResponse {
  const VeterinarioResponse({
    required this.id,
    required this.keycloakId,
    this.nombre,
  });

  factory VeterinarioResponse.fromJson(Map<String, Object?> json) =>
      VeterinarioResponse(
        id: (json['id']! as num).toInt(),
        keycloakId: json['keycloakId']! as String,
        nombre: json['nombre'] as String?,
      );

  final int id;
  final String keycloakId;
  final String? nombre;
}
