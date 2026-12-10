import '../datos/modelos_de_acceso.dart';
import '../datos/repositorio_de_acceso.dart';
import 'credencial.dart';

/// Inicio de sesión de la consola. Ningún widget conoce la librería ni el
/// protocolo: hoy habla con la API, que hace de BFF contra Keycloak
/// (ADR-0013); la consola nunca ve la página de Keycloak.
abstract interface class Autenticador {
  /// Canjea correo y contraseña y devuelve la sesión de identidad.
  ///
  /// Lanza un `ErrorDeApi` si la API rechaza las credenciales o no está
  /// disponible; el formulario muestra un mensaje único.
  Future<SesionOidc> iniciar({
    required String correo,
    required String contrasena,
  });

  /// Recupera una sesión que el cliente ya tuviera en memoria. La consola no
  /// persiste tokens (ADR-0004/0013): en producción siempre devuelve `null` y
  /// se entra con el formulario.
  Future<SesionOidc?> restaurar();
}

/// Login propio contra la API (ADR-0013), sin `openid_client`.
class AutenticadorDeApi implements Autenticador {
  AutenticadorDeApi(this._repositorio);

  final RepositorioDeAcceso _repositorio;

  @override
  Future<SesionOidc> iniciar({
    required String correo,
    required String contrasena,
  }) async {
    final tokens = await _repositorio.iniciar(
      correo: correo,
      contrasena: contrasena,
    );
    return CredencialDeApi(tokens, _repositorio);
  }

  @override
  Future<SesionOidc?> restaurar() async => null;
}

/// La sesión que devolvió la API, escondida tras la interfaz de sesión.
///
/// Guarda los tokens en memoria y los renueva o los revoca contra la API; no
/// conoce Keycloak.
class CredencialDeApi extends SesionOidc {
  CredencialDeApi(this._tokens, this._repositorio);

  final RepositorioDeAcceso _repositorio;
  TokensDeAcceso _tokens;

  @override
  String get acceso => _tokens.acceso;

  @override
  String? get idToken => _tokens.idToken;

  @override
  DateTime get vence => _tokens.vence;

  @override
  Set<String> get roles => rolesDelToken(acceso);

  @override
  Future<bool> renovar() async {
    try {
      _tokens = await _repositorio.renovar(_tokens.refresco);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> cerrar() async {
    try {
      await _repositorio.cerrar(_tokens.refresco);
    } on Object {
      // La sesión local ya se borró; el refresco vence solo en Keycloak.
    }
  }
}
