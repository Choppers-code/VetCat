import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'selector_de_archivos.dart';

/// Selector con un `<input type="file">` que no se agrega a la página. El
/// archivo se lee en memoria; nada se guarda en el navegador.
class _SelectorWeb implements SelectorDeArchivos {
  @override
  Future<ArchivoElegido?> elegir({required String acepta}) {
    final elegido = Completer<ArchivoElegido?>();
    final entrada = web.HTMLInputElement()
      ..type = 'file'
      ..accept = acepta;
    entrada.addEventListener(
      'change',
      ((web.Event _) {
        unawaited(_leer(entrada.files?.item(0), elegido));
      }).toJS,
    );
    entrada.addEventListener(
      'cancel',
      ((web.Event _) {
        if (!elegido.isCompleted) elegido.complete(null);
      }).toJS,
    );
    entrada.click();
    return elegido.future;
  }
}

/// Lee [archivo] en memoria y completa [elegido]; `null` si no hay archivo.
Future<void> _leer(
  web.File? archivo,
  Completer<ArchivoElegido?> elegido,
) async {
  if (archivo == null) {
    if (!elegido.isCompleted) elegido.complete(null);
    return;
  }
  try {
    final contenido = await archivo.arrayBuffer().toDart;
    if (!elegido.isCompleted) {
      elegido.complete(
        ArchivoElegido(
          nombre: archivo.name,
          tipo: archivo.type,
          bytes: contenido.toDart.asUint8List(),
        ),
      );
    }
  } on Object catch (error) {
    if (!elegido.isCompleted) elegido.completeError(error);
  }
}

SelectorDeArchivos crearSelectorDeArchivos() => _SelectorWeb();
