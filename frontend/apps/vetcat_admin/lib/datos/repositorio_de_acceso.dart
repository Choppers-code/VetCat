import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_acceso.dart';

/// Las llamadas del login propio (ADR-0013): la consola manda correo y
/// contraseña a la API y esta habla con Keycloak.
///
/// Van con un cliente sin token: las credenciales o el refresco viajan en el
/// cuerpo, nunca en la cabecera Authorization.
class RepositorioDeAcceso {
  RepositorioDeAcceso(this._api);

  final ApiCliente _api;

  Future<TokensDeAcceso> iniciar({
    required String correo,
    required String contrasena,
  }) => _api.enviar(
    '/sesion',
    cuerpo: {'correo': correo, 'contrasena': contrasena},
    convertir: (datos) =>
        TokensDeAcceso.fromJson(datos! as Map<String, Object?>),
  );

  Future<TokensDeAcceso> renovar(String refresco) => _api.enviar(
    '/sesion/renovar',
    cuerpo: {'refresco': refresco},
    convertir: (datos) =>
        TokensDeAcceso.fromJson(datos! as Map<String, Object?>),
  );

  Future<void> cerrar(String refresco) async {
    await _api.enviar<Object?>(
      '/sesion/cerrar',
      cuerpo: {'refresco': refresco},
      convertir: (datos) => datos,
    );
  }
}
