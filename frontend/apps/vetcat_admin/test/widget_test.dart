import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  testWidgets('sin sesión, la consola muestra el formulario de acceso', (
    tester,
  ) async {
    final entorno = Entorno();

    await entorno.abrir(tester);

    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('VetCat Admin'), findsOneWidget);
  });
}
