import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Descarga real en el navegador: un Blob con el PDF y un enlace temporal.
void descargarArchivo(List<int> bytes, String nombre) {
  final blob = web.Blob(
    [Uint8List.fromList(bytes).toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  (web.HTMLAnchorElement()
        ..href = url
        ..download = nombre)
      .click();
  web.URL.revokeObjectURL(url);
}

List<({List<int> bytes, String nombre})> get descargasDePrueba => const [];
