import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/notificaciones/campana_de_notificaciones.dart';
import 'package:vetcat_app/features/notificaciones/pantalla_de_notificaciones.dart';
import 'package:vetcat_app/features/notificaciones/repositorio_de_notificaciones.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';

/// Bandeja en memoria: cuenta las llamadas para comprobar quién pide la API y
/// actualiza su estado como lo haría el backend.
class NotificacionesFalsas implements RepositorioDeNotificaciones {
  List<Notificacion> avisos = [];
  int noLeidas = 0;
  Object? errorBandeja;
  Object? errorContador;
  Object? errorMarcar;
  int llamadasBandeja = 0;
  int llamadasContador = 0;
  int llamadasTodas = 0;
  final marcadas = <int>[];

  @override
  Future<BandejaDeNotificaciones> bandeja({int limite = 50}) async {
    llamadasBandeja++;
    if (errorBandeja != null) throw errorBandeja!;
    return BandejaDeNotificaciones(
      notificaciones: [...avisos],
      noLeidas: noLeidas,
    );
  }

  @override
  Future<int> contador() async {
    llamadasContador++;
    if (errorContador != null) throw errorContador!;
    return noLeidas;
  }

  @override
  Future<void> marcarLeida(int id) async {
    if (errorMarcar != null) throw errorMarcar!;
    marcadas.add(id);
    avisos = [for (final a in avisos) a.id == id ? _leida(a) : a];
    if (noLeidas > 0) noLeidas--;
  }

  @override
  Future<int> marcarTodasLeidas() async {
    if (errorMarcar != null) throw errorMarcar!;
    llamadasTodas++;
    avisos = [for (final a in avisos) _leida(a)];
    noLeidas = 0;
    return 0;
  }
}

Notificacion _leida(Notificacion a) => Notificacion(
  id: a.id,
  tipo: a.tipo,
  titulo: a.titulo,
  texto: a.texto,
  referenciaTipo: a.referenciaTipo,
  referenciaId: a.referenciaId,
  leida: true,
  creadaEn: a.creadaEn,
);

Notificacion aviso({
  int id = 1,
  String titulo = 'Recordatorio de cita',
  String texto = 'Tienes una cita próxima.',
  bool leida = false,
  DateTime? creadaEn,
}) => Notificacion(
  id: id,
  tipo: 'RECORDATORIO',
  titulo: titulo,
  texto: texto,
  leida: leida,
  creadaEn: creadaEn ?? DateTime(2026, 12, 8, 9, 30),
);

void main() {
  late NotificacionesFalsas notificaciones;

  setUp(() => notificaciones = NotificacionesFalsas());

  List<Override> overrides(List<String> roles) => [
    repositorioDeNotificacionesProvider.overrideWithValue(notificaciones),
    clinicaIdProvider.overrideWithValue(1),
    rolesProvider.overrideWithValue(roles),
  ];

  Future<void> abrir(
    WidgetTester tester, {
    Widget home = const PantallaDeNotificaciones(),
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: overrides(roles),
        child: MaterialApp(theme: VetcatTema.claro, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// La campana encima de la bandeja: así se comprueba que marcar un aviso
  /// también refresca el contador.
  Widget conCampana() => Scaffold(
    appBar: AppBar(actions: [CampanaDeNotificaciones(ruta: '/avisos')]),
    body: const PantallaDeNotificaciones(),
  );

  Future<void> abrirCampana(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            appBar: AppBar(actions: [CampanaDeNotificaciones(ruta: '/avisos')]),
          ),
        ),
        GoRoute(
          path: '/avisos',
          builder: (context, state) =>
              const Scaffold(body: Text('Bandeja abierta')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: overrides(roles),
        child: MaterialApp.router(
          theme: VetcatTema.claro,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('contrato', () {
    test('lee el aviso con su referencia y su fecha', () {
      final n = Notificacion.fromJson({
        'id': 7,
        'tipo': 'RECORDATORIO',
        'titulo': 'Cita próxima',
        'texto': 'Tienes una cita mañana.',
        'referenciaTipo': 'CITA',
        'referenciaId': 12,
        'leida': false,
        'creadaEn': '2026-12-08T15:04:05Z',
      });

      expect(n.id, 7);
      expect(n.tipo, 'RECORDATORIO');
      expect(n.titulo, 'Cita próxima');
      expect(n.texto, 'Tienes una cita mañana.');
      expect(n.referenciaTipo, 'CITA');
      expect(n.referenciaId, 12);
      expect(n.leida, isFalse);
      expect(n.creadaEn, DateTime.utc(2026, 12, 8, 15, 4, 5));
    });

    test('lee la bandeja con el contador del backend', () {
      final b = BandejaDeNotificaciones.fromJson({
        'notificaciones': [
          {
            'id': 1,
            'tipo': 'CITA',
            'titulo': 'Aviso',
            'texto': 'Texto general.',
            'referenciaTipo': null,
            'referenciaId': null,
            'leida': true,
            'creadaEn': '2026-12-08T10:00:00Z',
          },
        ],
        'noLeidas': 2,
      });

      expect(b.notificaciones.single.id, 1);
      expect(b.notificaciones.single.leida, isTrue);
      expect(b.notificaciones.single.referenciaTipo, isNull);
      expect(b.noLeidas, 2);
    });

    test('la fecha se escribe en la hora del dispositivo', () {
      expect(fechaDeAviso(DateTime(2026, 12, 8, 9, 5)), '08/12/2026 · 09:05');
    });
  });

  group('bandeja', () {
    testWidgets('lista cada aviso con texto, fecha y estado', (tester) async {
      notificaciones
        ..avisos = [
          aviso(
            id: 2,
            titulo: 'Vacuna próxima',
            texto: 'Revisa la cartilla de tu mascota.',
            creadaEn: DateTime(2026, 12, 8, 10),
          ),
          aviso(
            id: 1,
            titulo: 'Cita confirmada',
            texto: 'Tu cita quedó confirmada.',
            leida: true,
            creadaEn: DateTime(2026, 12, 7, 8, 15),
          ),
        ]
        ..noLeidas = 1;

      await abrir(tester);

      expect(find.text('Vacuna próxima'), findsOneWidget);
      expect(find.textContaining('Revisa la cartilla'), findsOneWidget);
      expect(
        find.textContaining('Sin leer · 08/12/2026 · 10:00'),
        findsOneWidget,
      );
      expect(find.text('Cita confirmada'), findsOneWidget);
      expect(find.textContaining('Leída · 07/12/2026 · 08:15'), findsOneWidget);
      expect(find.byTooltip('Marcar como leída'), findsOneWidget);
    });

    testWidgets('sin avisos lo dice', (tester) async {
      await abrir(tester);

      expect(find.text('No tienes avisos por ahora.'), findsOneWidget);
    });

    testWidgets('si falla la lista se puede reintentar', (tester) async {
      notificaciones.errorBandeja = errorDeApi(500, 'SQL: relación rota');
      await abrir(tester);

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      notificaciones
        ..errorBandeja = null
        ..avisos = [aviso()]
        ..noLeidas = 1;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(notificaciones.llamadasBandeja, 2);
      expect(find.text('Recordatorio de cita'), findsOneWidget);
    });

    testWidgets('marcar una como leída refresca la lista y el contador', (
      tester,
    ) async {
      notificaciones
        ..avisos = [aviso(id: 5)]
        ..noLeidas = 1;
      await abrir(tester, home: conCampana());

      expect(find.byType(Badge), findsOneWidget);
      expect(notificaciones.llamadasContador, 1);

      await tester.tap(find.byTooltip('Marcar como leída'));
      await tester.pumpAndSettle();

      expect(notificaciones.marcadas, [5]);
      expect(notificaciones.llamadasBandeja, 2);
      expect(notificaciones.llamadasContador, 2);
      expect(find.textContaining('Sin leer'), findsNothing);
      expect(find.textContaining('Leída'), findsOneWidget);
      expect(find.byType(Badge), findsNothing);
    });

    testWidgets('marcar todas las lee y deja el contador en cero', (
      tester,
    ) async {
      notificaciones
        ..avisos = [aviso(id: 1), aviso(id: 2, titulo: 'Otra cosa')]
        ..noLeidas = 2;
      await abrir(tester, home: conCampana());

      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.byTooltip('Marcar todas como leídas'));
      await tester.pumpAndSettle();

      expect(notificaciones.llamadasTodas, 1);
      expect(find.textContaining('Sin leer'), findsNothing);
      expect(find.byType(Badge), findsNothing);
      expect(find.textContaining('Leída'), findsNWidgets(2));
    });

    testWidgets('sin avisos sin leer no se puede marcar todas', (tester) async {
      notificaciones
        ..avisos = [aviso(leida: true)]
        ..noLeidas = 0;
      await abrir(tester);

      final boton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.done_all),
      );
      expect(boton.onPressed, isNull);
    });

    testWidgets('un fallo al marcar avisa y deja la lista', (tester) async {
      notificaciones
        ..avisos = [aviso(id: 5)]
        ..noLeidas = 1
        ..errorMarcar = errorDeApi(404, 'El aviso no existe en tu bandeja');
      await abrir(tester);

      await tester.tap(find.byTooltip('Marcar como leída'));
      await tester.pumpAndSettle();

      expect(find.text('El aviso no existe en tu bandeja'), findsOneWidget);
      expect(find.text('Recordatorio de cita'), findsOneWidget);
      expect(notificaciones.llamadasBandeja, 1);
    });

    testWidgets('la recepción no ve la bandeja ni pide el endpoint', (
      tester,
    ) async {
      await abrir(tester, roles: const ['recepcionista']);

      expect(notificaciones.llamadasBandeja, 0);
      expect(
        find.text('La bandeja de avisos es para cliente y veterinario.'),
        findsOneWidget,
      );
    });

    testWidgets('el cliente sí ve su bandeja', (tester) async {
      notificaciones
        ..avisos = [aviso()]
        ..noLeidas = 1;
      await abrir(tester, roles: const ['cliente']);

      expect(notificaciones.llamadasBandeja, 1);
      expect(find.text('Recordatorio de cita'), findsOneWidget);
    });
  });

  group('campana', () {
    testWidgets('muestra los avisos sin leer', (tester) async {
      notificaciones.noLeidas = 3;
      await abrirCampana(tester);

      expect(find.text('3'), findsOneWidget);
      expect(find.byType(Badge), findsOneWidget);
    });

    testWidgets('si falla el contador no enseña un número', (tester) async {
      notificaciones.errorContador = errorDeApi(500, 'boom');
      await abrirCampana(tester);

      expect(find.byTooltip('Avisos'), findsOneWidget);
      expect(find.byType(Badge), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
    });

    testWidgets('la recepción no la ve ni pide el contador', (tester) async {
      await abrirCampana(tester, roles: const ['recepcionista']);

      expect(find.byTooltip('Avisos'), findsNothing);
      expect(notificaciones.llamadasContador, 0);
    });

    testWidgets('el cliente también la tiene', (tester) async {
      await abrirCampana(tester, roles: const ['cliente']);

      expect(find.byTooltip('Avisos'), findsOneWidget);
    });

    testWidgets('abre la bandeja', (tester) async {
      await abrirCampana(tester);

      await tester.tap(find.byTooltip('Avisos'));
      await tester.pumpAndSettle();

      expect(find.text('Bandeja abierta'), findsOneWidget);
    });

    testWidgets('en la app llega a la bandeja desde la campana', (
      tester,
    ) async {
      final entorno = Entorno();
      entorno.extra.add(
        repositorioDeNotificacionesProvider.overrideWithValue(notificaciones),
      );
      await entorno.entrar(tester);

      await tester.tap(find.byTooltip('Avisos'));
      await tester.pumpAndSettle();

      expect(find.text('No tienes avisos por ahora.'), findsOneWidget);
      expect(notificaciones.llamadasContador, 1);
    });
  });
}
