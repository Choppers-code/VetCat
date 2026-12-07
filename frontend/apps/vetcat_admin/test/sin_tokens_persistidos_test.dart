import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la consola no usa almacenes persistentes para la sesión', () {
    // Los tokens viven en memoria (ADR-0004); sessionStorage solo guarda el
    // estado y el verificador de PKCE, que no son credenciales.
    final prohibido = RegExp(
      r'localStorage|shared_preferences|flutter_secure_storage|Hive',
    );
    final archivos = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((archivo) => archivo.path.endsWith('.dart'))
        .toList();
    expect(archivos, isNotEmpty);
    for (final archivo in archivos) {
      expect(
        prohibido.hasMatch(archivo.readAsStringSync()),
        isFalse,
        reason:
            '${archivo.path} usa un almacén persistente; los tokens van en memoria',
      );
    }
  });
}
