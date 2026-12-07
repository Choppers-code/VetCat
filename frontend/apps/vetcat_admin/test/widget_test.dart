import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  testWidgets('sin sesión, la consola pide entrar con Keycloak', (
    tester,
  ) async {
    final entorno = Entorno();

    await entorno.abrir(tester);

    expect(find.text('Entrar con Keycloak'), findsOneWidget);
    expect(find.text('VetCat Admin'), findsOneWidget);
  });
}
