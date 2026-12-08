import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/agenda/bandeja_de_cancelaciones.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_cancelaciones.dart';
import 'package:vetcat_app/features/cliente/ficha_de_mi_cita.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/notificaciones/campana_de_notificaciones.dart';
import 'package:vetcat_app/features/notificaciones/pantalla_de_notificaciones.dart';
import 'package:vetcat_app/features/notificaciones/repositorio_de_notificaciones.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/sesion/vista.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';
import 'bandeja_de_cancelaciones_test.dart' show CancelacionesFalsas, solicitud;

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
  final limitesPedidos = <int>[];

  @override
  Future<BandejaDeNotificaciones> bandeja({
    int limite = limiteDeLaBandeja,
  }) async {
    llamadasBandeja++;
    limitesPedidos.add(limite);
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
  String? referenciaTipo,
  int? referenciaId,
}) => Notificacion(
  id: id,
  tipo: 'RECORDATORIO',
  titulo: titulo,
  texto: texto,
  referenciaTipo: referenciaTipo,
  referenciaId: referenciaId,
  leida: leida,
  creadaEn: creadaEn ?? DateTime(2026, 12, 8, 9, 30),
);

CitaPortalResponse citaPortal(int id, DateTime inicio, {String? motivo}) =>
    CitaPortalResponse(
      id: id,
      mascotaId: 9,
      mascotaNombre: 'Luna',
      inicio: inicio,
      fin: inicio.add(const Duration(minutes: 30)),
      estado: EstadoDeCita.confirmada,
      tipo: 'CONSULTORIO',
      motivo: motivo,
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

  /// Bandeja dentro de un router real: así se comprueba a dónde lleva tocar.
  Future<void> abrirRutas(
    WidgetTester tester, {
    Vista vista = Vista.profesional,
  }) async {
    final router = GoRouter(
      initialLocation: '/avisos',
      routes: [
        GoRoute(
          path: '/avisos',
          builder: (context, state) => PantallaDeNotificaciones(vista: vista),
        ),
        GoRoute(
          path: '/cliente/citas/:id',
          builder: (context, state) =>
              Scaffold(body: Text('cita ${state.pathParameters['id']}')),
        ),
        GoRoute(
          path: '/veterinario/agenda',
          builder: (context, state) => const Scaffold(body: Text('agenda')),
        ),
        GoRoute(
          path: '/veterinario/cancelaciones/:id',
          builder: (context, state) =>
              Scaffold(body: Text('cancelación ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: overrides(const ['veterinario', 'cliente']),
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

  group('límite', () {
    testWidgets('pide el máximo del backend y avisa si la lista está llena', (
      tester,
    ) async {
      notificaciones
        ..avisos = [
          for (var i = 1; i <= limiteDeLaBandeja; i++)
            aviso(id: i, titulo: 'Aviso $i'),
        ]
        ..noLeidas = limiteDeLaBandeja;
      await abrir(tester);

      expect(notificaciones.limitesPedidos, [limiteDeLaBandeja]);
      expect(
        find.textContaining('Se muestran los 100 avisos más recientes'),
        findsOneWidget,
      );
    });

    testWidgets('con menos del máximo no avisa de truncado', (tester) async {
      notificaciones
        ..avisos = [
          for (var i = 1; i < limiteDeLaBandeja; i++)
            aviso(id: i, titulo: 'Aviso $i'),
        ]
        ..noLeidas = limiteDeLaBandeja - 1;
      await abrir(tester);

      expect(notificaciones.limitesPedidos, [limiteDeLaBandeja]);
      expect(find.textContaining('Se muestran los'), findsNothing);
    });
  });

  group('abrir el destino', () {
    testWidgets('un aviso de cita lleva a la cita del cliente y la marca', (
      tester,
    ) async {
      notificaciones
        ..avisos = [aviso(referenciaTipo: 'cita', referenciaId: 7)]
        ..noLeidas = 1;
      await abrirRutas(tester, vista: Vista.cliente);

      await tester.tap(find.text('Recordatorio de cita'));
      await tester.pumpAndSettle();

      expect(find.text('cita 7'), findsOneWidget);
      expect(notificaciones.marcadas, [1]);
    });

    testWidgets('un aviso de cita del personal lleva a la agenda', (
      tester,
    ) async {
      notificaciones.avisos = [
        aviso(referenciaTipo: 'cita', referenciaId: 7, leida: true),
      ];
      await abrirRutas(tester);

      await tester.tap(find.text('Recordatorio de cita'));
      await tester.pumpAndSettle();

      expect(find.text('agenda'), findsOneWidget);
    });

    testWidgets('un aviso de solicitud lleva a la bandeja de cancelaciones', (
      tester,
    ) async {
      notificaciones.avisos = [
        aviso(referenciaTipo: 'solicitud_cancelacion', referenciaId: 9),
      ];
      await abrirRutas(tester);

      await tester.tap(find.text('Recordatorio de cita'));
      await tester.pumpAndSettle();

      expect(find.text('cancelación 9'), findsOneWidget);
    });

    testWidgets('una referencia desconocida no inventa pantalla', (
      tester,
    ) async {
      notificaciones.avisos = [
        aviso(referenciaTipo: 'vacuna', referenciaId: 3),
      ];
      await abrir(tester);

      await tester.tap(find.text('Recordatorio de cita'));
      await tester.pumpAndSettle();

      expect(
        find.text('Este aviso no tiene un destino que se pueda abrir.'),
        findsOneWidget,
      );
      expect(find.byType(PantallaDeNotificaciones), findsOneWidget);
    });

    testWidgets('sin referencia no inventa pantalla', (tester) async {
      notificaciones.avisos = [aviso(leida: true)];
      await abrir(tester);

      await tester.tap(find.text('Recordatorio de cita'));
      await tester.pumpAndSettle();

      expect(
        find.text('Este aviso no tiene un destino que se pueda abrir.'),
        findsOneWidget,
      );
    });
  });

  group('ficha de mi cita', () {
    late PortalFalso portal;

    setUp(() => portal = PortalFalso());

    Future<void> abrirCita(WidgetTester tester, int id) async {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            repositorioDelPortalProvider.overrideWithValue(portal),
            clinicaIdProvider.overrideWithValue(1),
          ],
          child: MaterialApp(
            theme: VetcatTema.claro,
            home: FichaDeMiCita(id: id),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('muestra la cita referida', (tester) async {
      portal.citasDe = [
        citaPortal(7, DateTime(2026, 12, 8, 10), motivo: 'Vacuna anual'),
      ];
      await abrirCita(tester, 7);

      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Vacuna anual'), findsOneWidget);
      expect(find.text('Confirmada'), findsOneWidget);
    });

    testWidgets('si el id ya no está lo dice y ofrece la lista', (
      tester,
    ) async {
      portal.citasDe = [citaPortal(7, DateTime(2026, 12, 8, 10))];
      await abrirCita(tester, 99);

      expect(find.textContaining('ya no está disponible'), findsOneWidget);
      expect(find.text('Ir a Mis citas'), findsOneWidget);
    });

    testWidgets('un fallo de la lista se puede reintentar', (tester) async {
      portal.error = errorDeApi(500, 'SQL: boom');
      await abrirCita(tester, 7);

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });

  group('solicitud del aviso', () {
    late CancelacionesFalsas cancelaciones;

    setUp(() => cancelaciones = CancelacionesFalsas());

    Future<void> abrirCancelaciones(
      WidgetTester tester, {
      int? resaltar,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositorioDeCancelacionesProvider.overrideWithValue(cancelaciones),
            clinicaIdProvider.overrideWithValue(1),
          ],
          child: MaterialApp(
            theme: VetcatTema.claro,
            home: BandejaDeCancelaciones(resaltarId: resaltar),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('destaca y pone primero la solicitud del aviso', (
      tester,
    ) async {
      cancelaciones.lista = [
        solicitud(1, 10, 'Primera'),
        solicitud(2, 11, 'La del aviso'),
      ];
      await abrirCancelaciones(tester, resaltar: 2);

      final delAviso = find.text('Motivo del cliente: La del aviso');
      expect(delAviso, findsOneWidget);
      expect(
        tester.getTopLeft(delAviso).dy,
        lessThan(
          tester.getTopLeft(find.text('Motivo del cliente: Primera')).dy,
        ),
      );
      final tarjeta = tester.widget<Card>(
        find.ancestor(of: delAviso, matching: find.byType(Card)).first,
      );
      expect(tarjeta.shape, isNotNull);
    });

    testWidgets('también encuentra la solicitud por el id de la cita', (
      tester,
    ) async {
      cancelaciones.lista = [
        solicitud(1, 10, 'Primera'),
        solicitud(2, 11, 'La del aviso'),
      ];
      await abrirCancelaciones(tester, resaltar: 11);

      expect(
        tester.getTopLeft(find.text('Motivo del cliente: La del aviso')).dy,
        lessThan(
          tester.getTopLeft(find.text('Motivo del cliente: Primera')).dy,
        ),
      );
    });

    testWidgets('si ya no está pendiente lo dice', (tester) async {
      cancelaciones.lista = [solicitud(1, 10, 'Primera')];
      await abrirCancelaciones(tester, resaltar: 99);

      expect(
        find.text('La solicitud de ese aviso ya no está pendiente.'),
        findsOneWidget,
      );
    });
  });
}
