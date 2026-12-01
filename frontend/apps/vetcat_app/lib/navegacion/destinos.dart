/// Rutas de la app. Cada vista tiene su árbol y todo lo suyo cuelga de él.
abstract final class Rutas {
  static const veterinario = '/veterinario';
  static const cliente = '/cliente';

  /// `true` si [ubicacion] es [arbol] o está dentro de él.
  static bool pertenece(String ubicacion, String arbol) =>
      ubicacion == arbol || ubicacion.startsWith('$arbol/');
}
