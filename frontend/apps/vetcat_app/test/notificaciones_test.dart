import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetcat_app/features/cliente/repositorio_del_portal.dart';
import 'package:vetcat_app/features/notificaciones/bandeja_de_notificaciones.dart';
import 'package:vetcat_app/features/notificaciones/repositorio_de_cita_del_aviso.dart';
import 'package:vetcat_app/features/notificaciones/repositorio_de_notificaciones.dart';
import 'package:vetcat_app/navegacion/destinos.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_portal.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno());

  final campana = find.byIcon(Icons.notifications_outlined);

  String ubicacion(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

  Future<void> abrirBandeja(WidgetTester tester) async {
    await e.entrar(tester);
    await tester.tap(campana);
    await tester.pumpAndSettle();
  }

  group('campana', () {
    testWidgets('muestra cuántas hay sin leer', (tester) async {
      e.notificaciones.lista = [
        aviso(1, 'Nueva cita'),
        aviso(2, 'Cita cancelada'),
        aviso(3, 'Cita confirmada', leida: true),
      ];

      await e.entrar(tester);

      expect(campana, findsOneWidget);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('2')),
        findsOneWidget,
      );
    });

    testWidgets('sin avisos o si el contador falla, sin número', (
      tester,
    ) async {
      e.notificaciones.error = errorDeApi(500, 'SQL: falla');

      await e.entrar(tester);

      expect(campana, findsOneWidget);
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
      expect(find.textContaining('SQL'), findsNothing);
    });

    testWidgets('recepción no tiene bandeja', (tester) async {
      e.repositorio
        ..lista = [
          clinica(1, roles: const ['recepcionista']),
        ]
        ..alAbrir[1] = sesionDe(1, roles: const ['recepcionista']);

      await e.entrar(tester);

      expect(campana, findsNothing);
    });
  });

  group('bandeja del personal', () {
    testWidgets('lista los avisos y destaca los no leídos', (tester) async {
      e.notificaciones.lista = [
        aviso(1, 'Nueva cita'),
        aviso(2, 'Cita confirmada', leida: true),
      ];

      await abrirBandeja(tester);

      expect(ubicacion(tester), Rutas.notificacionesDelPersonal);
      expect(find.text('Nueva cita'), findsOneWidget);
      expect(find.text('Cita confirmada'), findsOneWidget);
      expect(find.text('08/12 09:05'), findsNWidgets(2));
      expect(find.byIcon(Icons.notifications_active), findsOneWidget);
      expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    });

    testWidgets('un aviso de cita lo marca leído y abre la cita exacta', (
      tester,
    ) async {
      final citas = CitasDelAvisoFalsas()..personal = citaDelPersonal();
      e.extra.add(repositorioDeCitaDelAvisoProvider.overrideWithValue(citas));
      e.notificaciones.lista = [aviso(4, 'Nueva cita', referenciaTipo: 'cita')];

      await abrirBandeja(tester);
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.leidas, [4]);
      expect(citas.pedidas, [(7, false)]);
      expect(find.text('Detalle de la cita'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Consultorio 2'), findsOneWidget);
      expect(find.text('Dra. Ruiz'), findsOneWidget);
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    });

    testWidgets('si la cita ya no existe lo dice y no inventa datos', (
      tester,
    ) async {
      final citas = CitasDelAvisoFalsas()
        ..error = errorDeApi(404, 'No encontrada');
      e.extra.add(repositorioDeCitaDelAvisoProvider.overrideWithValue(citas));
      e.notificaciones.lista = [aviso(4, 'Nueva cita', referenciaTipo: 'cita')];

      await abrirBandeja(tester);
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(
        find.text('Esta cita ya no existe o ya no está disponible para ti.'),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsNothing);
      expect(find.textContaining('No encontrada'), findsNothing);
    });

    testWidgets('si la cita falla por otra cosa, deja reintentar', (
      tester,
    ) async {
      final citas = CitasDelAvisoFalsas()..error = errorDeApi(500, 'SQL: falla');
      e.extra.add(repositorioDeCitaDelAvisoProvider.overrideWithValue(citas));
      e.notificaciones.lista = [aviso(4, 'Nueva cita', referenciaTipo: 'cita')];

      await abrirBandeja(tester);
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      citas
        ..error = null
        ..personal = citaDelPersonal();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('un aviso de cita antiguo sin id sigue abriendo la agenda', (
      tester,
    ) async {
      e.notificaciones.lista = [
        Notificacion(
          id: 4,
          titulo: 'Nueva cita',
          texto: 'Revisa la app para ver el detalle.',
          leida: false,
          creadaEn: DateTime(2026, 12, 8, 9, 5),
          referenciaTipo: 'cita',
        ),
      ];

      await abrirBandeja(tester);
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.leidas, [4]);
      expect(ubicacion(tester), Rutas.agenda);
    });

    testWidgets('un aviso sin destino solo se marca leído', (tester) async {
      e.notificaciones.lista = [aviso(5, 'Aviso general')];

      await abrirBandeja(tester);
      await tester.tap(find.text('Aviso general'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.leidas, [5]);
      expect(ubicacion(tester), Rutas.notificacionesDelPersonal);
      expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    });

    testWidgets('un aviso de solicitud de cancelación lleva a solicitudes', (
      tester,
    ) async {
      e.notificaciones.lista = [
        aviso(9, 'Cancelación pedida', referenciaTipo: 'solicitud_cancelacion'),
      ];

      await abrirBandeja(tester);
      await tester.tap(find.text('Cancelación pedida'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.leidas, [9]);
      expect(ubicacion(tester), Rutas.solicitudes);
    });

    testWidgets('un aviso ya leído no se vuelve a marcar', (tester) async {
      e.notificaciones.lista = [
        aviso(6, 'Nueva cita', leida: true, referenciaTipo: 'solicitud'),
      ];

      await abrirBandeja(tester);
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.leidas, isEmpty);
      expect(ubicacion(tester), Rutas.solicitudes);
    });

    testWidgets('marcar todas como leídas', (tester) async {
      e.notificaciones.lista = [aviso(1, 'Uno'), aviso(2, 'Dos')];

      await abrirBandeja(tester);
      await tester.tap(find.text('Marcar todas como leídas'));
      await tester.pumpAndSettle();

      expect(e.notificaciones.marcarTodas, 1);
      expect(find.byIcon(Icons.notifications_active), findsNothing);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Marcar todas como leídas'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('si marcar falla lo dice y no navega', (tester) async {
      e.notificaciones.lista = [aviso(4, 'Nueva cita', referenciaTipo: 'cita')];

      await abrirBandeja(tester);
      e.notificaciones.errorAlMarcar = errorDeApi(500, 'SQL: falla');
      await tester.tap(find.text('Nueva cita'));
      await tester.pumpAndSettle();

      expect(find.textContaining('SQL'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'El servidor tuvo un problema. Inténtalo más tarde.',
          ),
        ),
        findsOneWidget,
      );
      expect(ubicacion(tester), Rutas.notificacionesDelPersonal);
      expect(find.text('Nueva cita'), findsOneWidget);
    });

    testWidgets('si llega un aviso con la bandeja abierta, aparece', (
      tester,
    ) async {
      e.notificaciones.lista = [aviso(1, 'Uno', leida: true)];

      await abrirBandeja(tester);
      e.notificaciones.lista = [aviso(2, 'Nuevo'), ...e.notificaciones.lista];
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();

      expect(find.text('Nuevo'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    });

    testWidgets('vacía lo dice', (tester) async {
      await abrirBandeja(tester);

      expect(find.text('No tienes notificaciones.'), findsOneWidget);
    });

    testWidgets('si falla no enseña el texto del backend y deja reintentar', (
      tester,
    ) async {
      e.notificaciones.error = errorDeApi(500, 'SQL: relación inexistente');

      await abrirBandeja(tester);

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      e.notificaciones
        ..error = null
        ..lista = [aviso(1, 'Nueva cita')];
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Nueva cita'), findsOneWidget);
    });
  });

  group('bandeja por páginas', () {
    void tresAvisosDosPorPagina() {
      e.notificaciones
        ..lista = [aviso(3, 'Tres'), aviso(2, 'Dos'), aviso(1, 'Uno')]
        ..porPagina = 2;
    }

    testWidgets('muestra la primera página y ofrece cargar más', (
      tester,
    ) async {
      tresAvisosDosPorPagina();

      await abrirBandeja(tester);

      expect(find.text('Tres'), findsOneWidget);
      expect(find.text('Dos'), findsOneWidget);
      expect(find.text('Uno'), findsNothing);
      expect(find.text('Cargar más'), findsOneWidget);
      expect(e.notificaciones.pedidos, [null]);
    });

    testWidgets('cargar más añade la página con antesDe el último id', (
      tester,
    ) async {
      tresAvisosDosPorPagina();

      await abrirBandeja(tester);
      await tester.tap(find.text('Cargar más'));
      await tester.pumpAndSettle();

      expect(find.text('Uno'), findsOneWidget);
      expect(e.notificaciones.pedidos, [null, 2]);
      expect(find.text('Cargar más'), findsNothing);
    });

    testWidgets('no duplica avisos que ya estaban', (tester) async {
      e.notificaciones.responder = (antesDe) => antesDe == null
          ? PaginaDeNotificaciones(
              notificaciones: [aviso(3, 'Tres'), aviso(2, 'Dos')],
              hayMas: true,
            )
          : PaginaDeNotificaciones(
              notificaciones: [aviso(2, 'Dos'), aviso(1, 'Uno')],
              hayMas: false,
            );

      await abrirBandeja(tester);
      await tester.tap(find.text('Cargar más'));
      await tester.pumpAndSettle();

      expect(find.text('Dos'), findsOneWidget);
      expect(find.text('Uno'), findsOneWidget);
    });

    testWidgets('sin más avisos no ofrece cargar más', (tester) async {
      e.notificaciones.lista = [aviso(1, 'Uno')];

      await abrirBandeja(tester);

      expect(find.text('Uno'), findsOneWidget);
      expect(find.text('Cargar más'), findsNothing);
    });

    testWidgets('si falla la página lo dice y deja reintentar', (
      tester,
    ) async {
      tresAvisosDosPorPagina();

      await abrirBandeja(tester);
      e.notificaciones.error = errorDeApi(500, 'SQL: falla');
      await tester.tap(find.text('Cargar más'));
      await tester.pumpAndSettle();

      expect(find.textContaining('SQL'), findsNothing);
      expect(find.text('Tres'), findsOneWidget);
      expect(find.text('Cargar más'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      e.notificaciones.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Uno'), findsOneWidget);
      expect(e.notificaciones.pedidos, [null, 2, 2]);
    });

    testWidgets('un doble toque pide la página una sola vez', (tester) async {
      tresAvisosDosPorPagina();

      await abrirBandeja(tester);
      final espera = Completer<void>();
      e.notificaciones.espera = espera;

      await tester.tap(find.text('Cargar más'));
      await tester.tap(find.text('Cargar más'));
      await tester.pump();

      expect(e.notificaciones.pedidos, [null, 2]);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Cargar más'),
            )
            .onPressed,
        isNull,
      );

      espera.complete();
      await tester.pumpAndSettle();

      expect(find.text('Uno'), findsOneWidget);
      expect(e.notificaciones.pedidos, [null, 2]);
    });
  });

  testWidgets('el cliente abre su bandeja y un aviso de cita abre su cita', (
    tester,
  ) async {
    e.repositorio
      ..lista = [
        clinica(1, roles: const ['cliente']),
      ]
      ..alAbrir[1] = sesionDe(1, roles: const ['cliente']);
    e.extra.add(repositorioDelPortalProvider.overrideWithValue(PortalFalso()));
    final citas = CitasDelAvisoFalsas()..cliente = citaDelCliente();
    e.extra.add(repositorioDeCitaDelAvisoProvider.overrideWithValue(citas));
    e.notificaciones.lista = [
      aviso(8, 'Cita confirmada', referenciaTipo: 'cita'),
    ];

    await abrirBandeja(tester);
    expect(ubicacion(tester), Rutas.notificacionesDelCliente);

    await tester.tap(find.text('Cita confirmada'));
    await tester.pumpAndSettle();

    expect(e.notificaciones.leidas, [8]);
    expect(citas.pedidas, [(7, true)]);
    expect(find.text('Detalle de la cita'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Revisión'), findsOneWidget);
    // El portal no trae consultorio ni veterinario, y la app no los inventa.
    expect(find.textContaining('Consultorio'), findsNothing);
    expect(find.textContaining('Dra. Ruiz'), findsNothing);
  });

  test('solicitud y solicitud_cancelacion llevan al mismo destino', () {
    Notificacion conTipo(String tipo) => Notificacion(
      id: 1,
      titulo: 'Aviso',
      texto: 'Texto general',
      leida: false,
      creadaEn: DateTime(2026, 12, 8),
      referenciaTipo: tipo,
    );

    for (final tipo in ['solicitud', 'solicitud_cancelacion']) {
      expect(destinoDe(conTipo(tipo), deCliente: false), Rutas.solicitudes);
      expect(destinoDe(conTipo(tipo), deCliente: true), Rutas.clienteCitas);
    }
  });

  test('la cita del aviso se pide al endpoint de cada rol', () async {
    final api = _ApiDeCitasFalsa();
    final repositorio = RepositorioDeCitaDelAviso(api);

    await repositorio.delPersonal(7);
    await repositorio.delCliente(8);

    expect(api.rutas, ['/citas/7', '/portal/citas/8']);
  });

  test('la bandeja pide el máximo de avisos que acepta la API', () async {
    final api = _ApiFalsa();

    await RepositorioDeNotificaciones(api).bandeja();

    expect(api.ruta, '/notificaciones');
    expect(api.parametros, {'limite': 100});
  });

  test('con antesDe pide los antiguos y lee hayMas', () async {
    final api = _ApiFalsa(hayMas: true);

    final pagina = await RepositorioDeNotificaciones(api).bandeja(antesDe: 7);

    expect(api.parametros, {'limite': 100, 'antesDe': 7});
    expect(pagina.notificaciones, isEmpty);
    expect(pagina.hayMas, isTrue);
  });

  test('el modelo lee el contrato', () {
    final a = Notificacion.fromJson({
      'id': 3,
      'tipo': 'CITA',
      'titulo': 'Nueva cita',
      'texto': 'Texto general',
      'referenciaTipo': 'cita',
      'referenciaId': 7,
      'leida': false,
      'creadaEn': '2026-12-08T15:05:00Z',
    });

    expect(a.id, 3);
    expect(a.referenciaTipo, 'cita');
    expect(a.referenciaId, 7);
    expect(a.leida, isFalse);
    expect(a.creadaEn, DateTime.utc(2026, 12, 8, 15, 5).toLocal());
    expect(recibeNotificaciones(['recepcionista', 'clinica_admin']), isFalse);
    expect(recibeNotificaciones(['recepcionista', 'cliente']), isTrue);
  });
}

CitaResponse citaDelPersonal() => CitaResponse(
  id: 7,
  mascotaId: 3,
  veterinarioId: 5,
  tipo: TipoDeCita.consultorio,
  inicio: DateTime(2026, 12, 9, 9, 30),
  fin: DateTime(2026, 12, 9, 10),
  estado: EstadoDeCita.confirmada,
  motivo: 'Vacunación',
  mascotaNombre: 'Luna',
  propietarioNombre: 'Ana Pérez',
  consultorioNombre: 'Consultorio 2',
  veterinarioNombre: 'Dra. Ruiz',
);

CitaPortalResponse citaDelCliente() => CitaPortalResponse(
  id: 8,
  mascotaId: 9,
  mascotaNombre: 'Luna',
  inicio: DateTime.utc(2026, 12, 9, 9, 30),
  fin: DateTime.utc(2026, 12, 9, 10),
  estado: EstadoDeCita.confirmada,
  tipo: 'CONSULTORIO',
  motivo: 'Revisión',
);

/// Cita del aviso en memoria: anota qué id pidió cada vista y responde lo
/// preparado o su error.
class CitasDelAvisoFalsas implements RepositorioDeCitaDelAviso {
  final pedidas = <(int, bool)>[];
  CitaResponse? personal;
  CitaPortalResponse? cliente;
  Object? error;

  @override
  Future<CitaResponse> delPersonal(int id) async {
    pedidas.add((id, false));
    if (error != null) throw error!;
    return personal!;
  }

  @override
  Future<CitaPortalResponse> delCliente(int id) async {
    pedidas.add((id, true));
    if (error != null) throw error!;
    return cliente!;
  }
}

/// API falsa que anota la ruta y responde una cita válida del tipo pedido.
class _ApiDeCitasFalsa extends Fake implements ApiCliente {
  final rutas = <String>[];

  @override
  Future<T> obtener<T>(
    String ruta, {
    Map<String, Object?>? parametros,
    required T Function(Object? datos) convertir,
  }) async {
    rutas.add(ruta);
    return convertir(
      ruta.startsWith('/portal')
          ? citaDelCliente().toJson()
          : citaDelPersonal().toJson(),
    );
  }
}

/// API falsa que anota lo que pide el repositorio y devuelve una bandeja vacía.
class _ApiFalsa extends Fake implements ApiCliente {
  _ApiFalsa({this.hayMas = false});

  final bool hayMas;
  String? ruta;
  Map<String, Object?>? parametros;

  @override
  Future<T> obtener<T>(
    String ruta, {
    Map<String, Object?>? parametros,
    required T Function(Object? datos) convertir,
  }) async {
    this.ruta = ruta;
    this.parametros = parametros;
    return convertir({
      'notificaciones': <Object?>[],
      'noLeidas': 0,
      'hayMas': hayMas,
    });
  }
}
