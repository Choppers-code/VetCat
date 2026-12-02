import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no hay colores escritos a mano en la consola', () {
    // Los colores viven solo en packages/ui (VetcatColores).
    final prohibido = RegExp(r'Color\(0x|Color\.from|Colors\.');
    final archivos = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(archivos, isNotEmpty);
    for (final f in archivos) {
      expect(
        prohibido.hasMatch(f.readAsStringSync()),
        isFalse,
        reason: '${f.path} escribe un color a mano; usa VetcatColores',
      );
    }
  });
}
