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

/// Veterinario activo de la clínica (`GET /veterinarios`). El catálogo no
/// guarda nombres: el listado trae solo identificadores y la pantalla los
/// muestra como «Veterinario N».
class VeterinarioResponse {
  const VeterinarioResponse({required this.id, required this.keycloakId});

  factory VeterinarioResponse.fromJson(Map<String, Object?> json) =>
      VeterinarioResponse(
        id: (json['id']! as num).toInt(),
        keycloakId: json['keycloakId']! as String,
      );

  final int id;
  final String keycloakId;
}
