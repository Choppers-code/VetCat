import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  Future<void> abrirConfiguracion(
    WidgetTester tester, {
    Set<String> roles = const {'clinica_admin'},
  }) async {
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: roles);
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

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  testWidgets('muestra los datos actuales y la zona solo para leer', (
    tester,
  ) async {
    await abrirConfiguracion(tester);

    expect(find.text('Datos generales'), findsOneWidget);
    expect(find.text('Clínica Uno'), findsWidgets);
    expect(find.text('Av. Siempre Viva 742'), findsOneWidget);
    expect(find.text('America/Mexico_City'), findsOneWidget);
    expect(find.text('La cambia la plataforma.'), findsOneWidget);
  });

  testWidgets('guarda y manda los opcionales vacíos como null', (tester) async {
    await abrirConfiguracion(tester);

    await tester.enterText(campo('Nombre'), '  Clínica Norte  ');
    await tester.enterText(campo('Dirección (opcional)'), '   ');
    await tester.enterText(campo('Correo (opcional)'), 'hola@norte.mx');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final enviado = e.configuracion.guardados.single;
    expect(enviado.nombre, 'Clínica Norte');
    expect(enviado.direccion, isNull);
    expect(enviado.telefono, '555 123 4567');
    expect(enviado.correo, 'hola@norte.mx');
    expect(enviado.horarioAtencion, isNull);
    expect(enviado.aJson().containsKey('zonaHoraria'), isFalse);
    expect(find.text('Datos de la clínica guardados'), findsOneWidget);
  });

  testWidgets('no manda nada si el nombre o el correo no valen', (
    tester,
  ) async {
    await abrirConfiguracion(tester);

    await tester.enterText(campo('Nombre'), ' ');
    await tester.enterText(campo('Correo (opcional)'), 'sin-arroba');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Escribe el nombre de la clínica.'), findsOneWidget);
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(e.configuracion.guardados, isEmpty);
  });

  testWidgets('respeta los largos máximos del contrato', (tester) async {
    await abrirConfiguracion(tester);

    await tester.enterText(campo('Nombre'), 'x' * 101);
    await tester.enterText(campo('Teléfono (opcional)'), '1' * 31);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Máximo 100 caracteres.'), findsOneWidget);
    expect(find.text('Máximo 30 caracteres.'), findsOneWidget);
    expect(e.configuracion.guardados, isEmpty);
  });

  testWidgets('un 422 muestra el motivo del backend y conserva lo escrito', (
    tester,
  ) async {
    e.configuracion.errorAlGuardar = errorDeApi(
      422,
      'El correo no tiene un formato válido',
    );
    await abrirConfiguracion(tester);

    await tester.enterText(campo('Horario de atención (opcional)'), 'L-V 9-18');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('El correo no tiene un formato válido'), findsOneWidget);
    expect(find.text('L-V 9-18'), findsOneWidget);
    expect(find.text('Datos de la clínica guardados'), findsNothing);
  });

  testWidgets('si no carga, lo dice y deja reintentar', (tester) async {
    e.configuracion.errorAlLeer = errorDeApi(500, 'NullPointerException');
    await abrirConfiguracion(tester);

    expect(find.textContaining('NullPointer'), findsNothing);
    expect(find.text('Reintentar'), findsOneWidget);

    e.configuracion.errorAlLeer = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Datos generales'), findsOneWidget);
  });

  testWidgets('otro rol no ve la configuración en el menú', (tester) async {
    e.sesiones.alAbrir[1] = sesionDe(1, roles: ['recepcionista']);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: {'recepcionista'});
    e.sesiones.lista = [
      clinica(1, roles: ['recepcionista']),
    ];
    await e.abrir(tester);

    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Configuración'),
      ),
      findsNothing,
    );
  });
}
