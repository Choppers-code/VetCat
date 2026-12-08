import 'selector_de_imagen.dart';

/// Fuera de web no hay selector de archivos; la consola solo corre en web y
/// las pruebas usan su propio doble.
class SelectorDeImagenEnMemoria implements SelectorDeImagen {
  @override
  Future<ImagenElegida?> elegir() async => null;
}

SelectorDeImagen crearSelectorDeImagen() => SelectorDeImagenEnMemoria();
