import 'selector_de_imagen_memoria.dart'
    if (dart.library.js_interop) 'selector_de_imagen_web.dart'
    as implementacion;

/// Imagen elegida por la persona, antes de subirla.
class ImagenElegida {
  const ImagenElegida({
    required this.bytes,
    required this.tipo,
    required this.nombre,
  });

  final List<int> bytes;
  final String tipo;
  final String nombre;
}

/// Lo que el logo necesita del navegador: abrir el selector de archivos y
/// devolver la imagen. En pruebas se sustituye por un doble.
abstract interface class SelectorDeImagen {
  Future<ImagenElegida?> elegir();
}

SelectorDeImagen crearSelectorDeImagen() =>
    implementacion.crearSelectorDeImagen();
