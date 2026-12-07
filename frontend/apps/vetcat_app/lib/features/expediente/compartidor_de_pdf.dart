import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

/// Comparte (o imprime) un PDF que ya generó la API. Es una interfaz para
/// poder probar la pantalla sin el plugin; la implementación real usa
/// `printing`, la misma librería que la consola.
abstract interface class CompartidorDePdf {
  Future<void> compartir(Uint8List bytes, String nombre);
}

/// Implementación real: entrega los bytes a la hoja de compartir del sistema.
/// No escribe el archivo en el dispositivo ni lo guarda en ningún almacén.
class CompartidorDePdfConPrinting implements CompartidorDePdf {
  const CompartidorDePdfConPrinting();

  @override
  Future<void> compartir(Uint8List bytes, String nombre) =>
      Printing.sharePdf(bytes: bytes, filename: nombre);
}

final compartidorDePdfProvider = Provider<CompartidorDePdf>(
  (ref) => const CompartidorDePdfConPrinting(),
);
