import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/features/sesion/acceso.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_admin/sesion/credencial.dart';
import 'package:vetcat_admin/sesion/token_en_memoria.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  testWidgets('sin sesión, muestra el formulario de acceso', (tester) async {
    await e.abrir(tester);

    expect(find.byKey(claveCorreo), findsOneWidget);
    expect(find.byKey(claveContrasena), findsOneWidget);
    expect(find.byKey(claveEntrar), findsOneWidget);
  });

  testWidgets('si el login falla, avisa sin revelar el motivo', (tester) async {
    e.auth.errorAlIniciar = StateError('detalle interno');

    await e.abrir(tester);

    expect(find.byKey(claveError), findsOneWidget);
    expect(find.text(mensajeDeAccesoFallido), findsOneWidget);
    expect(find.textContaining('detalle interno'), findsNothing);
  });

  testWidgets('las credenciales escritas llegan al autenticador', (
    tester,
  ) async {
    await e.abrir(tester);

    await e.entrar(tester, correo: 'recepcion@vetcat.dev', clave: 'otra-clave');

    expect(e.auth.intentos, [('recepcion@vetcat.dev', 'otra-clave')]);
  });

  testWidgets('el enlace de recuperación abre el flujo de Keycloak', (
    tester,
  ) async {
    e.emisorKeycloak = 'http://keycloak/realms/vetcat';
    await e.abrir(tester);

    await tester.tap(find.byKey(claveRecuperar));
    await tester.pumpAndSettle();

    expect(
      e.enlace.abiertos.single.toString(),
      'http://keycloak/realms/vetcat/login-actions/reset-credentials?client_id=vetcat-admin',
    );
  });

  testWidgets('tras un fallo no conserva la contraseña', (tester) async {
    await e.abrir(tester);
    e.auth.errorAlIniciar = const ErrorDeApi(
      tipo: TipoDeError.noAutenticado,
      mensaje: 'Correo o contraseña incorrectos',
    );

    await e.entrar(tester, clave: 'secreto-que-no-debe-quedar');

    final campo = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(claveContrasena),
        matching: find.byType(EditableText),
      ),
    );
    expect(campo.controller.text, isEmpty);
  });

  testWidgets('un 429 explica el límite sin revelar el correo', (tester) async {
    await e.abrir(tester);
    e.auth.errorAlIniciar = const ErrorDeApi(
      tipo: TipoDeError.desconocido,
      mensaje: 'Demasiadas peticiones',
      codigoHttp: 429,
    );

    await e.entrar(tester);

    expect(find.text(mensajeDeDemasiadosIntentos), findsOneWidget);
    expect(find.textContaining('demo@vetcat.dev'), findsNothing);
  });

  testWidgets('un login rechazado muestra el aviso único', (tester) async {
    await e.abrir(tester);
    e.auth.errorAlIniciar = const ErrorDeApi(
      tipo: TipoDeError.noAutenticado,
      mensaje: 'Correo o contraseña incorrectos',
    );

    await e.entrar(tester);

    expect(find.byKey(claveError), findsOneWidget);
    expect(find.text(mensajeDeAccesoFallido), findsOneWidget);
    expect(find.textContaining('Correo o contraseña'), findsNothing);
  });

  testWidgets('super_admin ve las áreas de plataforma', (tester) async {
    e.auth.alIniciar = SesionFalsa();

    await e.abrir(tester);

    expect(find.text('Clínicas (plataforma)'), findsOneWidget);
    expect(find.text('Planes'), findsWidgets);
    expect(find.text('Mi plan'), findsNothing);
  });

  testWidgets('clinica_admin con una clínica la abre y ve «Mi plan»', (
    tester,
  ) async {
    e.auth.alIniciar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    e.sesiones.alAbrir[1] = sesionDe(1);

    await e.abrir(tester);

    expect(e.sesiones.aperturas, [1]);
    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Mi plan'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('una ruta de plataforma sin rol muestra «No tienes permiso»', (
    tester,
  ) async {
    e.auth.alIniciar = SesionFalsa(rolesDePrueba: {'clinica_admin'});
    e.sesiones.lista = [clinica(1)];
    await e.abrir(tester);

    GoRouter.of(tester.element(find.byType(NavigationRail)))
        .go(Rutas.plataformaPlanes);
    await tester.pumpAndSettle();

    expect(find.text('No tienes permiso'), findsOneWidget);
  });

  testWidgets('cerrar sesión olvida los tokens y cierra en la API', (
    tester,
  ) async {
    final identidad = SesionFalsa();
    e.auth.alIniciar = identidad;
    await e.abrir(tester);

    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(identidad.cierres, 1);
    expect(find.byKey(claveCorreo), findsOneWidget);
  });

  group('TokenEnMemoria', () {
    late ProviderContainer contenedor;
    late SesionFalsa identidad;
    late ProveedorDeToken tokens;

    Future<void> abrirContenedor() async {
      identidad = SesionFalsa(rolesDePrueba: {'clinica_admin'});
      e = Entorno()
        ..auth.alIniciar = identidad
        ..sesiones.lista = [clinica(1)]
        ..sesiones.alAbrir[1] = sesionDe(1, token: 'token-clinica');
      contenedor = ProviderContainer(overrides: e.overrides);
      addTearDown(contenedor.dispose);
      contenedor.listen(sesionProvider, (_, _) {});
      await pumpEventQueue();
      tokens = contenedor.read(tokenEnMemoriaProvider);
    }

    test('elige el token por ruta y lo olvida al cerrar sesión', () async {
      await abrirContenedor();

      expect(await tokens.token('/plataforma/clinicas'), 'token-identidad');
      expect(await tokens.token('/clinica/plan'), 'token-clinica');

      await contenedor.read(sesionProvider.notifier).cerrar();

      expect(await tokens.token('/plataforma/clinicas'), isNull);
      expect(await tokens.token('/clinica/plan'), isNull);
      expect(identidad.cierres, 1);
    });

    test('un 401 de identidad renueva con Keycloak', () async {
      await abrirContenedor();

      expect(await tokens.renovar('/plataforma/planes'), isTrue);

      expect(identidad.renovaciones, 1);
      expect(e.sesiones.aperturas, [1]);
    });

    test('un 401 de negocio reabre la clínica con la identidad', () async {
      await abrirContenedor();
      e.sesiones.aperturas.clear();

      expect(await tokens.renovar('/clinica/plan'), isTrue);

      expect(e.sesiones.aperturas, [1]);
      expect(identidad.renovaciones, 0);
    });
  });
}
