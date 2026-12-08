import 'dart:typed_data';

import 'selector_de_archivos_memoria.dart'
    if (dart.library.js_interop) 'selector_de_archivos_web.dart'
    as implementacion;

/// Archivo que la persona eligió en su equipo.
class ArchivoElegido {
  const ArchivoElegido({
    required this.nombre,
    required this.tipo,
    required this.bytes,
  });

  final String nombre;

  /// Tipo MIME que informa el navegador, por ejemplo `image/png`.
  final String tipo;
  final Uint8List bytes;
}

/// Abre el selector de archivos del navegador. `null` si la persona cancela.
abstract interface class SelectorDeArchivos {
  Future<ArchivoElegido?> elegir({required String acepta});
}

/// En web, el selector real; fuera de web, uno que no elige nada (las
/// pruebas lo sustituyen).
SelectorDeArchivos crearSelectorDeArchivos() =>
    implementacion.crearSelectorDeArchivos();
