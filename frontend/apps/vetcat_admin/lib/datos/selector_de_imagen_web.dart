import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'selector_de_imagen.dart';

/// Abre el diálogo del navegador y lee la imagen elegida como bytes.
class SelectorDeImagenWeb implements SelectorDeImagen {
  @override
  Future<ImagenElegida?> elegir() async {
    final entrada = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/png,image/jpeg';
    // El diálogo termina con «change» (hay archivo) o con «cancel» (se cerró).
    final eleccion = Completer<void>();
    void terminar(web.Event _) {
      if (!eleccion.isCompleted) eleccion.complete();
    }

    entrada.addEventListener('change', terminar.toJS);
    entrada.addEventListener('cancel', terminar.toJS);
    entrada.click();
    await eleccion.future;
    final archivo = entrada.files?.item(0);
    // Se limpia para poder elegir otra vez el mismo archivo.
    entrada.value = '';
    if (archivo == null) return null;
    final lector = web.FileReader();
    final leido = Completer<void>();
    lector.addEventListener(
      'load',
      ((web.Event _) {
        if (!leido.isCompleted) leido.complete();
      }).toJS,
    );
    lector.readAsArrayBuffer(archivo);
    await leido.future;
    final buffer = (lector.result! as JSArrayBuffer).toDart;
    return ImagenElegida(
      bytes: Uint8List.view(buffer),
      tipo: archivo.type,
      nombre: archivo.name,
    );
  }
}

SelectorDeImagen crearSelectorDeImagen() => SelectorDeImagenWeb();
