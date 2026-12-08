import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/selector_de_imagen.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  testWidgets('sin logo lo dice y sube el elegido', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Logo');

    expect(find.textContaining('no tiene logo'), findsOneWidget);

    e.selectorDeImagen.imagen = ImagenElegida(
      bytes: pngMinimo,
      tipo: 'image/png',
      nombre: 'logo.png',
    );
    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(e.configuracion.logosSubidos, hasLength(1));
    expect(e.configuracion.logosSubidos.single.$2, 'image/png');
    expect(find.text('Logo guardado'), findsOneWidget);
  });

  testWidgets('un archivo que no es PNG ni JPG no se sube', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Logo');

    e.selectorDeImagen.imagen = ImagenElegida(
      bytes: pngMinimo,
      tipo: 'text/plain',
      nombre: 'notas.txt',
    );
    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(find.text('El logo debe ser PNG o JPG.'), findsOneWidget);
    expect(e.configuracion.logosSubidos, isEmpty);
  });

  testWidgets('más de 500 KB no se sube', (tester) async {
    await abrirConfiguracion(tester, e, pestana: 'Logo');

    e.selectorDeImagen.imagen = ImagenElegida(
      bytes: List.filled(512001, 0),
      tipo: 'image/png',
      nombre: 'grande.png',
    );
    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(find.text('El logo no puede pasar de 500 KB.'), findsOneWidget);
    expect(e.configuracion.logosSubidos, isEmpty);
  });

  testWidgets('con logo, se ve y se puede quitar', (tester) async {
    e.configuracion.logoActual = LogoDeClinica(
      bytes: pngMinimo,
      tipo: 'image/png',
    );
    await abrirConfiguracion(tester, e, pestana: 'Logo');

    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Quitar logo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Quitar'));
    await tester.pumpAndSettle();

    expect(e.configuracion.logosQuitados, 1);
    expect(find.text('Logo quitado'), findsOneWidget);
  });

  testWidgets('un 403 muestra el texto fijo y no el del backend', (
    tester,
  ) async {
    e.configuracion.errorAlLeerLogo = errorDeApi(403, 'Forbidden interno');
    await abrirConfiguracion(tester, e, pestana: 'Logo');

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
    expect(find.textContaining('Forbidden interno'), findsNothing);
  });
}
