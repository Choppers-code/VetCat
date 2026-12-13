import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/sesion/servidor.dart';

import 'apoyo.dart';

class _AlmacenDeServidorFalso implements AlmacenDeServidor {
  String? guardado;

  @override
  Future<String?> leer() async => guardado;

  @override
  Future<void> guardar(String host) async => guardado = host;
}

void main() {
  test('de lo que se pega queda solo la computadora', () {
    for (final texto in [
      '192.168.137.1',
      ' http://192.168.137.1:8090/api/v1 ',
      '192.168.137.1:8080',
    ]) {
      expect(Servidor.desdeTexto(texto)?.host, '192.168.137.1', reason: texto);
    }
    for (final texto in ['', '   ', 'mi laptop', 'http://', '-x-']) {
      expect(Servidor.desdeTexto(texto), isNull, reason: texto);
    }
  });

  test('las dos direcciones salen de la misma computadora', () {
    const servidor = Servidor('192.168.137.1');

    expect(servidor.urlApi, 'http://192.168.137.1:8090/api/v1');
    expect(servidor.emisor, 'http://192.168.137.1:8080/realms/vetcat');
  });

  testWidgets('la dirección se escribe al entrar y queda guardada', (
    tester,
  ) async {
    final almacen = _AlmacenDeServidorFalso();
    final e = Entorno()
      ..extra.add(almacenDeServidorProvider.overrideWithValue(almacen));
    await e.abrir(tester);

    await tester.tap(find.text('Configurar servidor'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mi laptop');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe una dirección'), findsOneWidget);
    expect(almacen.guardado, isNull);

    await tester.enterText(find.byType(TextField), '192.168.137.1');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(almacen.guardado, '192.168.137.1');
    expect(find.text('Servidor: 192.168.137.1'), findsOneWidget);
  });

  testWidgets('recuerda la dirección guardada al abrir', (tester) async {
    final e = Entorno()
      ..extra.add(
        servidorInicialProvider.overrideWithValue(const Servidor('10.0.0.7')),
      );
    await e.abrir(tester);

    expect(find.text('Servidor: 10.0.0.7'), findsOneWidget);
  });
}
