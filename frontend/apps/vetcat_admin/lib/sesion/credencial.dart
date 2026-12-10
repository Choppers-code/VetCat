import 'dart:convert';

/// Aviso único del formulario: no distingue correo inexistente, contraseña
/// mala ni API caída.
const mensajeDeAccesoFallido = 'No se pudo iniciar sesión. Inténtalo de nuevo.';

/// Aviso del límite de intentos (429). Tampoco revela si el correo existe.
const mensajeDeDemasiadosIntentos =
    'Demasiados intentos. Espera un momento y vuelve a intentarlo.';

/// Roles del realm que la consola usa para sus guardas.
const rolSuperAdmin = 'super_admin';
const rolClinicaAdmin = 'clinica_admin';
const rolRecepcionista = 'recepcionista';
const rolVeterinario = 'veterinario';

/// Sesión de identidad. Vive solo en memoria (ADR-0003/0004/0013).
abstract class SesionOidc {
  String get acceso;
  String? get idToken;
  DateTime get vence;
  Set<String> get roles;

  /// Margen de 30 s para no mandar un token que vence en el camino.
  bool get vigente =>
      vence.isAfter(DateTime.now().add(const Duration(seconds: 30)));

  /// Renueva con el token de refresco contra la API. `false` si ya no lo
  /// acepta.
  Future<bool> renovar();

  /// Termina la sesión: revoca el refresco en la API (IDA-004).
  Future<void> cerrar();
}

/// Carga útil de un JWT, o `null` si no se puede leer.
Map<String, Object?>? cargaDelToken(String token) {
  final partes = token.split('.');
  if (partes.length != 3) return null;
  try {
    final texto = utf8.decode(base64Url.decode(base64Url.normalize(partes[1])));
    final carga = jsonDecode(texto);
    return carga is Map<String, Object?> ? carga : null;
  } on Object {
    return null;
  }
}

/// Roles de realm del token de identidad. Solo para la interfaz: el backend
/// decide siempre con el token firmado.
Set<String> rolesDelToken(String token) {
  final carga = cargaDelToken(token);
  final realm = carga?['realm_access'];
  final roles = realm is Map ? realm['roles'] : null;
  return roles is List ? roles.whereType<String>().toSet() : <String>{};
}
