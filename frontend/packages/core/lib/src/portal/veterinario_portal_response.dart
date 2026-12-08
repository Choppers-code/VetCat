/// Veterinario activo que el cliente puede elegir al pedir cita
/// (`GET /portal/veterinarios`, AGE-017). Solo id y nombre: el portal no
/// expone la identidad de Keycloak ni el consultorio.
class VeterinarioPortalResponse {
  const VeterinarioPortalResponse({required this.id, this.nombre});

  factory VeterinarioPortalResponse.fromJson(Map<String, Object?> json) =>
      VeterinarioPortalResponse(
        id: (json['id']! as num).toInt(),
        nombre: json['nombre'] as String?,
      );

  final int id;

  /// Puede faltar en membresías anteriores; se muestra «Veterinario N».
  final String? nombre;

  String get etiqueta => nombre ?? 'Veterinario $id';
}
