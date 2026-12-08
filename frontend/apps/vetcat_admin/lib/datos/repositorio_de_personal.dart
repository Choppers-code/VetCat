import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_personal.dart';

/// Personal de la clínica activa (CON-002 a CON-004), con el token de la
/// clínica. La clínica sale del token; nunca va en la petición.
class RepositorioDePersonal {
  RepositorioDePersonal(this._api);

  final ApiCliente _api;

  Future<List<MiembroDelPersonal>> personal() => _api.obtener(
    '/clinica/personal',
    convertir: (datos) => [
      for (final miembro in datos! as List<Object?>)
        MiembroDelPersonal.desdeJson(miembro! as Map<String, Object?>),
    ],
  );

  Future<MiembroDelPersonal> agregar(PersonalRequest datos) => _api.enviar(
    '/clinica/personal',
    cuerpo: datos.aJson(),
    convertir: _miembro,
  );

  Future<MiembroDelPersonal> cambiarRoles(
    String keycloakId,
    RolesRequest datos,
  ) => _api.actualizar(
    '/clinica/personal/$keycloakId/roles',
    cuerpo: datos.aJson(),
    convertir: _miembro,
  );

  Future<MiembroDelPersonal> desactivar(String keycloakId) => _api.enviar(
    '/clinica/personal/$keycloakId/desactivar',
    convertir: _miembro,
  );

  Future<MiembroDelPersonal> reactivar(String keycloakId) => _api.enviar(
    '/clinica/personal/$keycloakId/reactivar',
    convertir: _miembro,
  );

  static MiembroDelPersonal _miembro(Object? datos) =>
      MiembroDelPersonal.desdeJson(datos! as Map<String, Object?>);
}
