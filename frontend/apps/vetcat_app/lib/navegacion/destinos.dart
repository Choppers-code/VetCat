/// Rutas de la app. Cada vista tiene su árbol y todo lo suyo cuelga de él.
abstract final class Rutas {
  static const veterinario = '/veterinario';
  static const cliente = '/cliente';

  static const clienteMascotas = '$cliente/mascotas';
  static const clienteCitas = '$cliente/citas';
  static const clientePerfil = '$cliente/perfil';
  static const clienteNotificaciones = '$cliente/notificaciones';
  static const propietarios = '$veterinario/propietarios';
  static const agenda = '$veterinario/agenda';
  static const nuevaCita = '$agenda/nueva';
  static const vacunas = '$veterinario/vacunas';
  static const solicitudes = '$veterinario/solicitudes';
  static const cancelaciones = '$veterinario/cancelaciones';
  static const notificaciones = '$veterinario/notificaciones';

  static String clienteMascota(int id) => '$clienteMascotas/$id';

  static String clienteCita(int id) => '$clienteCitas/$id';

  static String cancelacion(int id) => '$cancelaciones/$id';

  static String mascota(int id) => '$propietarios/mascotas/$id';

  static String consulta(int id) => '$veterinario/consultas/$id';

  /// `true` si [ubicacion] es [arbol] o está dentro de él.
  static bool pertenece(String ubicacion, String arbol) =>
      ubicacion == arbol || ubicacion.startsWith('$arbol/');
}
