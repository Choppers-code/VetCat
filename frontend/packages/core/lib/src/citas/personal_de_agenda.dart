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

/// Veterinario activo de la clínica (`GET /veterinarios`). El listado trae solo
/// identificadores, sin nombre: la pantalla los muestra como «Veterinario N».
///
/// **Supuesto**: el endpoint llega con el PR #368 y todavía no figura en
/// `docs/api/v1/openapi.yaml`; la forma `{id, keycloakId}` es la de ese PR.
class VeterinarioResponse {
  const VeterinarioResponse({required this.id, this.keycloakId});

  factory VeterinarioResponse.fromJson(Map<String, Object?> json) =>
      VeterinarioResponse(
        id: (json['id']! as num).toInt(),
        keycloakId: json['keycloakId'] as String?,
      );

  final int id;
  final String? keycloakId;
}
