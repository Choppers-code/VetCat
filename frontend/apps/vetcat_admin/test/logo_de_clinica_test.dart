import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/selector_de_archivos.dart';
import 'package:vetcat_admin/features/clinica/logo_de_clinica.dart';

import 'apoyo.dart';

ArchivoElegido archivo(
  String nombre, {
  String tipo = 'image/png',
  int largo = 1024,
}) => ArchivoElegido(nombre: nombre, tipo: tipo, bytes: Uint8List(largo));

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirConfiguracion(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    await e.abrir(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Configuración'),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('tipo del logo', () {
    test('acepta PNG y JPG por tipo o, si falta, por extensión', () {
      expect(tipoDelLogo(archivo('a.bin')), 'image/png');
      expect(tipoDelLogo(archivo('a.jpg', tipo: 'image/jpeg')), 'image/jpeg');
      expect(tipoDelLogo(archivo('logo.JPEG', tipo: '')), 'image/jpeg');
      expect(tipoDelLogo(archivo('logo.png', tipo: '')), 'image/png');
    });

    test('rechaza otros formatos aunque la extensión diga imagen', () {
      expect(tipoDelLogo(archivo('logo.png', tipo: 'image/gif')), isNull);
      expect(tipoDelLogo(archivo('logo.svg', tipo: '')), isNull);
    });
  });

  testWidgets('sin logo lo dice y ofrece subirlo', (tester) async {
    await abrirConfiguracion(tester);

    expect(find.text('Logo en los documentos'), findsOneWidget);
    expect(find.text('La clínica no tiene logo.'), findsOneWidget);
    expect(find.text('Subir logo'), findsOneWidget);
    expect(find.text('Quitar logo'), findsNothing);
  });

  testWidgets('sube un PNG y recarga el logo', (tester) async {
    e.archivos.siguiente = archivo('logo.png');
    await abrirConfiguracion(tester);

    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(e.archivos.aceptados.single, 'image/png,image/jpeg');
    expect(e.configuracion.logosSubidos.single, (1024, 'image/png'));
    expect(find.text('Logo actualizado'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Reemplazar logo'), findsOneWidget);
  });

  testWidgets('no sube un archivo de más de 500 KB', (tester) async {
    e.archivos.siguiente = archivo('grande.png', largo: maximoDelLogo + 1);
    await abrirConfiguracion(tester);

    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(find.text('El logo debe pesar como máximo 500 KB.'), findsOneWidget);
    expect(e.configuracion.logosSubidos, isEmpty);
  });

  testWidgets('no sube un formato que no sea PNG ni JPG', (tester) async {
    e.archivos.siguiente = archivo('logo.gif', tipo: 'image/gif');
    await abrirConfiguracion(tester);

    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(find.text('El logo debe ser PNG o JPG.'), findsOneWidget);
    expect(e.configuracion.logosSubidos, isEmpty);
  });

  testWidgets('cancelar el selector no hace nada', (tester) async {
    await abrirConfiguracion(tester);

    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(e.configuracion.logosSubidos, isEmpty);
    expect(find.text('Logo actualizado'), findsNothing);
  });

  testWidgets('un 422 del backend se muestra tal cual', (tester) async {
    e.archivos.siguiente = archivo('logo.png');
    await abrirConfiguracion(tester);
    e.configuracion.errorDelLogo = errorDeApi(422, 'El logo pasa de 500 KB.');

    await tester.tap(find.text('Subir logo'));
    await tester.pumpAndSettle();

    expect(find.text('El logo pasa de 500 KB.'), findsOneWidget);
    expect(find.text('Logo actualizado'), findsNothing);
  });

  testWidgets('quitar pide confirmación y luego lo quita', (tester) async {
    e.configuracion.logoActual = Uint8List(10);
    await abrirConfiguracion(tester);

    await tester.tap(find.text('Quitar logo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(e.configuracion.logosQuitados, 0);

    await tester.tap(find.text('Quitar logo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar'));
    await tester.pumpAndSettle();

    expect(e.configuracion.logosQuitados, 1);
    expect(find.text('Logo quitado'), findsOneWidget);
    expect(find.text('La clínica no tiene logo.'), findsOneWidget);
  });

  testWidgets('si el logo no carga, los datos generales siguen', (
    tester,
  ) async {
    e.configuracion.errorDelLogo = errorDeApi(500, 'boom');
    await abrirConfiguracion(tester);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Av. Siempre Viva 742'), findsOneWidget);
  });
}
