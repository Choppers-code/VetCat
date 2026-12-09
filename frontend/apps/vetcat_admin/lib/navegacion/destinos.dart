/// Rutas de la consola.
abstract final class Rutas {
  static const acceso = '/acceso';
  static const espera = '/espera';
  static const inicio = '/';
  static const callback = '/admin/callback';
  static const sinPermiso = '/sin-permiso';

  static const clinicas = '/clinicas';
  static const plataforma = '/plataforma';
  static const plataformaClinicas = '$plataforma/clinicas';
  static const plataformaPlanes = '$plataforma/planes';
  static String plataformaClinica(int id) => '$plataformaClinicas/$id';
  static const clinica = '/clinica';
  static const miPlan = '$clinica/plan';
  static const personal = '$clinica/personal';
  static const reportes = '$clinica/reportes';
  static const inventario = '$clinica/inventario';
  static const caja = '$clinica/caja';
  static const configuracion = '$clinica/configuracion';
  static const propietarios = '$clinica/propietarios';
  static String propietario(int id) => '$propietarios/$id';
  static const agenda = '$clinica/agenda';
  static const vacunas = '$clinica/vacunas';

  /// Historial y carnet de una mascota; solo el administrador.
  static String expediente(int propietarioId, int mascotaId) =>
      '${propietario(propietarioId)}/mascotas/$mascotaId';

  static final _expediente = RegExp(r'^/clinica/propietarios/[^/]+/mascotas/');

  /// `true` si [ubicacion] es el expediente de alguna mascota.
  static bool esExpediente(String ubicacion) => _expediente.hasMatch(ubicacion);

  /// `true` si [ubicacion] es [arbol] o cuelga de él.
  static bool pertenece(String ubicacion, String arbol) =>
      ubicacion == arbol || ubicacion.startsWith('$arbol/');
}
