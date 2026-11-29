import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

void main() {
  Future<void> mostrar(WidgetTester tester, Widget hijo) => tester.pumpWidget(
    MaterialApp(
      theme: VetcatTema.claro,
      home: Scaffold(body: Center(child: hijo)),
    ),
  );

  final dibujos = <String, Widget>{
    'logo': const VetcatLogo(ancho: 100),
    'perro': const VetcatPerro(tamano: 100),
    'gato': const VetcatGato(tamano: 100),
  };

  dibujos.forEach((nombre, dibujo) {
    testWidgets('$nombre se pinta con el ancho pedido', (tester) async {
      await mostrar(tester, dibujo);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byWidget(dibujo)).width, 100);
    });
  });

  testWidgets('el fondo de ondas muestra su contenido', (tester) async {
    await mostrar(tester, const VetcatFondoDeOndas(child: Text('contenido')));

    expect(tester.takeException(), isNull);
    expect(find.text('contenido').hitTestable(), findsOneWidget);
  });

  testWidgets('la marca dice VetCat', (tester) async {
    await mostrar(tester, const VetcatMarca());

    expect(find.text('VetCat'), findsOneWidget);
  });
}
