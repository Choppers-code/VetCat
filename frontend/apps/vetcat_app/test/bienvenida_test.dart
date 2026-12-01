import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/sesion/pantallas_de_sesion.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

void main() {
  Future<void> abrir(
    WidgetTester tester, {
    bool fallo = false,
    Size tamano = const Size(360, 640),
  }) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: PantallaDeAcceso(fallo: fallo),
        ),
      ),
    );
  }

  testWidgets('muestra la marca, el lema y las ilustraciones', (tester) async {
    await abrir(tester);

    expect(find.byType(VetcatLogo), findsOneWidget);
    expect(find.text('VetCat'), findsOneWidget);
    expect(find.textContaining('Salud y bienestar'), findsOneWidget);
    expect(find.byType(VetcatPerro), findsOneWidget);
    expect(find.byType(VetcatGato), findsOneWidget);
  });

  testWidgets('en una pantalla pequeña el botón y el error se ven', (
    tester,
  ) async {
    await abrir(tester, fallo: true, tamano: const Size(320, 520));

    expect(tester.takeException(), isNull);
    expect(find.text('Iniciar sesión').hitTestable(), findsOneWidget);
    expect(find.text(mensajeDeAccesoFallido).hitTestable(), findsOneWidget);
  });
}
