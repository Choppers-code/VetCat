/// Roles que se asignan al personal desde la consola, en el orden en que se
/// muestran. `cliente` y `super_admin` no se asignan aquí (CON-003).
const rolesDePersonal = ['clinica_admin', 'veterinario', 'recepcionista'];

/// Nombre de un rol para la pantalla.
String etiquetaDeRol(String rol) => switch (rol) {
  'clinica_admin' => 'Administrador',
  'veterinario' => 'Veterinario',
  'recepcionista' => 'Recepción',
  _ => rol,
};

/// Una persona del personal de la clínica (`GET /clinica/personal`) con la
/// unión de sus roles.
class MiembroDelPersonal {
  const MiembroDelPersonal({
    required this.keycloakId,
    required this.roles,
    required this.activo,
    this.nombre,
  });

  factory MiembroDelPersonal.desdeJson(Map<String, Object?> json) =>
      MiembroDelPersonal(
        keycloakId: json['keycloakId']! as String,
        roles: [
          for (final rol in (json['roles'] as List<Object?>? ?? const []))
            rol! as String,
        ],
        activo: json['estado'] == 'ACTIVO',
        nombre: json['nombre'] as String?,
      );

  final String keycloakId;
  final List<String> roles;
  final bool activo;
  final String? nombre;
}

/// Cuerpo de `POST /clinica/personal`: alta (o actualización) de una persona
/// por su correo (CON-002).
class PersonalRequest {
  const PersonalRequest({
    required this.correo,
    required this.nombre,
    required this.roles,
  });

  final String correo;
  final String nombre;
  final List<String> roles;

  Map<String, Object?> aJson() => {
    'correo': correo.trim(),
    'nombre': nombre.trim(),
    'roles': roles,
  };
}

/// Cuerpo de `PUT /clinica/personal/{keycloakId}/roles`. Un [nombre] vacío no
/// cambia el que ya tiene.
class RolesRequest {
  const RolesRequest({required this.roles, this.nombre});

  final List<String> roles;
  final String? nombre;

  Map<String, Object?> aJson() => {
    'roles': roles,
    if (nombre != null && nombre!.trim().isNotEmpty) 'nombre': nombre!.trim(),
  };
}
