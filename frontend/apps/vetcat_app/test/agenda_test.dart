import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/ficha_de_cita.dart';
import 'package:vetcat_app/features/agenda/pantalla_de_agenda.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_solicitudes.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'apoyo.dart';

CitaResponse cita(
  int id,
  DateTime inicio, {
  EstadoDeCita estado = EstadoDeCita.confirmada,
  TipoDeCita tipo = TipoDeCita.consultorio,
  String? motivo,
  int veterinarioId = 2,
  String? mascotaNombre,
  String? propietarioNombre,
  String? consultorioNombre,
  String? veterinarioNombre,
  String? veterinarioKeycloakId,
}) => CitaResponse(
  id: id,
  mascotaId: 3,
  veterinarioId: veterinarioId,
  tipo: tipo,
  consultorioId: tipo == TipoDeCita.consultorio ? 1 : null,
  inicio: inicio,
  fin: inicio.add(const Duration(minutes: 30)),
  estado: estado,
  motivo: motivo,
  mascotaNombre: mascotaNombre,
  propietarioNombre: propietarioNombre,
  consultorioNombre: consultorioNombre,
  veterinarioNombre: veterinarioNombre,
  veterinarioKeycloakId: veterinarioKeycloakId,
);

/// Agenda en memoria: devuelve las citas que caen en el rango pedido.
class AgendaFalsa implements RepositorioDeAgenda {
  List<CitaResponse> citas = [];
  Object? error;
  final rangos = <RangoDeAgenda>[];

  @override
  Future<List<CitaResponse>> consultar(
    RangoDeAgenda rango, {
    int? veterinarioId,
    int? consultorioId,
  }) async {
    rangos.add(rango);
    if (error != null) throw error!;
    return [
      for (final c in citas)
        if (!c.inicio.isBefore(rango.desde) && c.inicio.isBefore(rango.hasta))
          c,
    ];
  }
}

void main() {
  // Jueves 3 de diciembre de 2026; la semana va del lunes 30 de noviembre.
  // `hoy` es la hora local del teléfono y las citas van en `DateTime.utc`,
  // como las entrega `InstanteEnHoraLocal` (#507).
  final hoy = DateTime(2026, 12, 3, 22, 40);
  late AgendaFalsa agenda;
  setUp(() => agenda = AgendaFalsa());

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeAgendaProvider.overrideWithValue(agenda),
          ahoraProvider.overrideWithValue(hoy),
          clinicaIdProvider.overrideWithValue(1),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: const Scaffold(body: PantallaDeAgenda()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('día', () {
    testWidgets('empieza en hoy y pide solo ese día', (tester) async {
      await abrir(tester);

      expect(find.text('jueves 3 dic 2026'), findsOneWidget);
      expect(agenda.rangos.single.desde, DateTime.utc(2026, 12, 3));
      expect(agenda.rangos.single.hasta, DateTime.utc(2026, 12, 4));
    });

    testWidgets(
      'muestra hora, lugar, estado y motivo en la hora de la clínica',
      (tester) async {
        agenda.citas = [
          cita(
            1,
            DateTime.utc(2026, 12, 3, 9),
            estado: EstadoDeCita.pendiente,
            motivo: 'Vacuna',
          ),
        ];
        await abrir(tester);

        expect(find.text('09:00 – 09:30 · Consultorio'), findsOneWidget);
        expect(find.text('Pendiente'), findsOneWidget);
        expect(find.textContaining('Vacuna'), findsOneWidget);
      },
    );

    testWidgets(
      'con los nombres del contrato muestra mascota, propietario y consultorio',
      (tester) async {
        agenda.citas = [
          cita(
            1,
            DateTime.utc(2026, 12, 3, 9),
            mascotaNombre: 'Luna',
            propietarioNombre: 'Ana Torres',
            consultorioNombre: 'Consultorio 1',
          ),
        ];
        await abrir(tester);

        expect(find.text('09:00 – 09:30 · Consultorio 1'), findsOneWidget);
        expect(find.textContaining('Luna · Ana Torres'), findsOneWidget);
        expect(find.textContaining('Mascota 3'), findsNothing);
      },
    );

    testWidgets('con el nombre del contrato muestra el veterinario', (
      tester,
    ) async {
      agenda.citas = [
        cita(
          1,
          DateTime.utc(2026, 12, 3, 9),
          mascotaNombre: 'Luna',
          consultorioNombre: 'Consultorio 1',
          veterinarioNombre: 'Dra. Ana',
        ),
      ];
      await abrir(tester);

      expect(find.textContaining('Luna · Dra. Ana'), findsOneWidget);
      expect(find.textContaining('Veterinario 2'), findsNothing);
    });

    testWidgets('una cita a domicilio se distingue y se ordena por hora', (
      tester,
    ) async {
      agenda.citas = [
        cita(2, DateTime.utc(2026, 12, 3, 11), tipo: TipoDeCita.domicilio),
        cita(1, DateTime.utc(2026, 12, 3, 8)),
      ];
      await abrir(tester);

      expect(find.text('11:00 – 11:30 · A domicilio'), findsOneWidget);
      final primera = tester.getTopLeft(
        find.text('08:00 – 08:30 · Consultorio'),
      );
      final segunda = tester.getTopLeft(
        find.text('11:00 – 11:30 · A domicilio'),
      );
      expect(primera.dy, lessThan(segunda.dy));
    });

    testWidgets('un día sin citas lo dice', (tester) async {
      await abrir(tester);

      expect(find.text('Sin citas'), findsOneWidget);
    });

    testWidgets('los cinco estados se leen con texto', (tester) async {
      agenda.citas = [
        for (final (i, e) in EstadoDeCita.values.indexed)
          cita(i, DateTime.utc(2026, 12, 3, 8 + i), estado: e),
      ];
      await abrir(tester);

      for (final t in [
        'Pendiente',
        'Confirmada',
        'Atendida',
        'No asistió',
        'Cancelada',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
    });

    testWidgets('anterior y siguiente cambian de día y piden ese rango', (
      tester,
    ) async {
      agenda.citas = [cita(1, DateTime.utc(2026, 12, 4, 10))];
      await abrir(tester);

      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('viernes 4 dic 2026'), findsOneWidget);
      expect(find.text('10:00 – 10:30 · Consultorio'), findsOneWidget);
      expect(agenda.rangos.last.desde, DateTime.utc(2026, 12, 4));

      await tester.tap(find.byTooltip('Anterior'));
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pumpAndSettle();
      expect(find.text('miércoles 2 dic 2026'), findsOneWidget);

      await tester.tap(find.text('Hoy'));
      await tester.pumpAndSettle();
      expect(find.text('jueves 3 dic 2026'), findsOneWidget);
    });
  });

  group('línea de tiempo', () {
    Finder etiqueta(String texto) => find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == texto,
    );

    testWidgets('marca el hueco libre entre dos citas', (tester) async {
      agenda.citas = [
        cita(1, DateTime.utc(2026, 12, 3, 9)),
        cita(2, DateTime.utc(2026, 12, 3, 11)),
        // 30 min después de la anterior: no deja hueco.
        cita(3, DateTime.utc(2026, 12, 3, 11, 45)),
      ];
      await abrir(tester);

      expect(find.text('Libre · 09:30 – 11:00'), findsOneWidget);
      expect(find.textContaining('Libre · 11:30'), findsNothing);
    });

    testWidgets('una cita cancelada no ocupa la agenda', (tester) async {
      agenda.citas = [
        cita(1, DateTime.utc(2026, 12, 3, 9), estado: EstadoDeCita.cancelada),
        cita(2, DateTime.utc(2026, 12, 3, 9, 30)),
        cita(3, DateTime.utc(2026, 12, 3, 10, 30)),
      ];
      await abrir(tester);

      expect(find.textContaining('Libre'), findsOneWidget);
      expect(find.text('Libre · 10:00 – 10:30'), findsOneWidget);
    });

    testWidgets('la semana no muestra huecos', (tester) async {
      agenda.citas = [
        cita(1, DateTime.utc(2026, 12, 3, 9)),
        cita(2, DateTime.utc(2026, 12, 3, 11)),
      ];
      await abrir(tester);
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Libre'), findsNothing);
    });

    testWidgets('hoy marca la hora actual y otro día no', (tester) async {
      agenda.citas = [cita(1, DateTime.utc(2026, 12, 3, 9))];
      await abrir(tester);

      expect(etiqueta('Ahora, 22:40'), findsOneWidget);

      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pumpAndSettle();
      expect(etiqueta('Ahora, 22:40'), findsNothing);
    });

    testWidgets('la hora actual queda entre las citas de antes y después', (
      tester,
    ) async {
      agenda.citas = [
        cita(1, DateTime.utc(2026, 12, 3, 22), mascotaNombre: 'Antes'),
        cita(2, DateTime.utc(2026, 12, 3, 23), mascotaNombre: 'Despues'),
      ];
      await abrir(tester);

      double alto(Finder f) => tester.getTopLeft(f).dy;
      final ahora = alto(etiqueta('Ahora, 22:40'));
      expect(alto(find.textContaining('Antes')), lessThan(ahora));
      expect(alto(find.textContaining('Despues')), greaterThan(ahora));
    });

    testWidgets('la tira de la semana abre el día tocado', (tester) async {
      await abrir(tester);

      await tester.tap(etiqueta('lunes 30 nov 2026'));
      await tester.pumpAndSettle();

      expect(find.text('lunes 30 nov 2026'), findsOneWidget);
      expect(agenda.rangos.last.desde, DateTime.utc(2026, 11, 30));
    });
  });

  group('semana', () {
    Future<void> aSemana(WidgetTester tester) async {
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();
    }

    testWidgets('pide de lunes a lunes y agrupa por día', (tester) async {
      agenda.citas = [
        cita(1, DateTime.utc(2026, 11, 30, 9)),
        cita(2, DateTime.utc(2026, 12, 6, 16)),
        cita(3, DateTime.utc(2026, 12, 7, 9)),
      ];
      await abrir(tester);
      await aSemana(tester);

      expect(find.text('30 nov – 6 dic 2026'), findsOneWidget);
      expect(agenda.rangos.last.desde, DateTime.utc(2026, 11, 30));
      expect(agenda.rangos.last.hasta, DateTime.utc(2026, 12, 7));
      expect(find.text('lunes 30 nov 2026'), findsOneWidget);
      expect(find.text('domingo 6 dic 2026'), findsOneWidget);
      expect(find.text('09:00 – 09:30 · Consultorio'), findsOneWidget);
      expect(find.text('16:00 – 16:30 · Consultorio'), findsOneWidget);
      // La del lunes siguiente no entra en esta semana.
      expect(find.text('Sin citas'), findsNWidgets(5));
    });

    testWidgets('siguiente salta una semana y mantiene la vista', (
      tester,
    ) async {
      await abrir(tester);
      await aSemana(tester);

      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('7 dic – 13 dic 2026'), findsOneWidget);
      expect(find.text('lunes 7 dic 2026'), findsOneWidget);
    });

    testWidgets('volver a día conserva la fecha elegida', (tester) async {
      await abrir(tester);
      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pumpAndSettle();
      await aSemana(tester);
      await tester.tap(find.text('Día'));
      await tester.pumpAndSettle();

      expect(find.text('viernes 4 dic 2026'), findsOneWidget);
    });
  });

  group('errores', () {
    testWidgets('un 403 muestra el texto fijo y permite reintentar', (
      tester,
    ) async {
      agenda.error = const ErrorDeApi(
        tipo: TipoDeError.prohibido,
        mensaje: 'x',
      );
      await abrir(tester);

      expect(
        find.text(ErrorDeApi.mensajePorTipo(TipoDeError.prohibido)),
        findsOneWidget,
      );
      agenda.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Sin citas'), findsOneWidget);
    });

    testWidgets('un 422 muestra el mensaje del backend', (tester) async {
      agenda.error = const ErrorDeApi(
        tipo: TipoDeError.entradaInvalida,
        mensaje: 'El rango no es válido.',
      );
      await abrir(tester);

      expect(find.text('El rango no es válido.'), findsOneWidget);
    });
  });

  group('leyenda, estados y ficha (#196)', () {
    final nueve = DateTime.utc(2026, 12, 3, 9);
    final diez = DateTime.utc(2026, 12, 3, 10);

    testWidgets('la leyenda lista a los veterinarios del rango', (
      tester,
    ) async {
      agenda.citas = [
        cita(1, nueve, veterinarioId: 5),
        cita(2, diez, veterinarioId: 2),
        cita(3, diez.add(const Duration(hours: 1)), veterinarioId: 5),
      ];
      await abrir(tester);

      expect(find.byType(FilterChip), findsNWidgets(2));
      expect(find.text('Veterinario 2'), findsWidgets);
      expect(find.text('Veterinario 5'), findsWidgets);
    });

    testWidgets('la leyenda y la ficha usan el nombre si viene', (
      tester,
    ) async {
      agenda.citas = [
        cita(1, nueve, veterinarioId: 5, veterinarioNombre: 'Dra. Ana'),
      ];
      await abrir(tester);

      expect(find.widgetWithText(FilterChip, 'Dra. Ana'), findsOneWidget);
      expect(find.text('Veterinario 5'), findsNothing);

      await tester.tap(find.textContaining('09:00 – 09:30'));
      await tester.pumpAndSettle();
      expect(find.text('Dra. Ana'), findsWidgets);
    });

    testWidgets('elegir un veterinario filtra sin volver a pedir la agenda', (
      tester,
    ) async {
      agenda.citas = [
        cita(1, nueve, veterinarioId: 5, motivo: 'de cinco'),
        cita(2, diez, veterinarioId: 2, motivo: 'de dos'),
      ];
      await abrir(tester);
      expect(agenda.rangos, hasLength(1));

      await tester.tap(find.widgetWithText(FilterChip, 'Veterinario 5'));
      await tester.pumpAndSettle();
      expect(find.textContaining('de cinco'), findsOneWidget);
      expect(find.textContaining('de dos'), findsNothing);
      expect(agenda.rangos, hasLength(1));

      await tester.tap(find.widgetWithText(FilterChip, 'Veterinario 5'));
      await tester.pumpAndSettle();
      expect(find.textContaining('de dos'), findsOneWidget);
    });

    testWidgets('el color de un veterinario no cambia con el filtro', (
      tester,
    ) async {
      agenda.citas = [
        cita(1, nueve, veterinarioId: 5),
        cita(2, diez, veterinarioId: 2),
      ];
      await abrir(tester);

      Color? borde(String veterinario) {
        final caja = tester.widget<DecoratedBox>(
          find
              .ancestor(
                of: find.textContaining('· $veterinario'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        return ((caja.decoration as BoxDecoration).border! as Border)
            .left
            .color;
      }

      final antes = borde('Veterinario 5');
      expect(antes, isNot(borde('Veterinario 2')));
      await tester.tap(find.widgetWithText(FilterChip, 'Veterinario 5'));
      await tester.pumpAndSettle();
      expect(borde('Veterinario 5'), antes);
    });

    testWidgets('una cita cancelada sigue visible, atenuada y con su texto', (
      tester,
    ) async {
      agenda.citas = [cita(1, nueve, estado: EstadoDeCita.cancelada)];
      await abrir(tester);

      expect(find.text('Cancelada'), findsOneWidget);
      final opacidad = tester.widget<Opacity>(
        find.ancestor(
          of: find.text('Cancelada'),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacidad.opacity, lessThan(1));
    });

    testWidgets('tocar una cita abre su ficha y se cierra', (tester) async {
      agenda.citas = [cita(1, nueve, motivo: 'Vacuna anual')];
      await abrir(tester);

      await tester.tap(find.textContaining('Vacuna anual'));
      await tester.pumpAndSettle();
      expect(find.text('03/12/2026 · 09:00 – 09:30'), findsOneWidget);
      expect(find.text('Motivo: Vacuna anual'), findsOneWidget);
      expect(find.text('En consultorio'), findsOneWidget);
      // Sin nombre en el contrato, la ficha respalda con el identificador.
      expect(
        find.descendant(
          of: find.byType(FichaDeCita),
          matching: find.text('Veterinario 2'),
        ),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Motivo: Vacuna anual'), findsNothing);
    });

    testWidgets('la ficha de una cancelada lo avisa', (tester) async {
      agenda.citas = [cita(1, nueve, estado: EstadoDeCita.cancelada)];
      await abrir(tester);

      await tester.tap(find.textContaining('09:00 – 09:30'));
      await tester.pumpAndSettle();
      expect(find.textContaining('se canceló'), findsOneWidget);
    });
  });

  // #437: en un teléfono chico con letra grande la hoja se cortaba y
  // escondía Reprogramar y Cancelar.
  testWidgets('la ficha cabe en un teléfono chico con letra grande', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final pendiente = cita(
      1,
      DateTime.utc(2026, 12, 4, 9),
      estado: EstadoDeCita.pendiente,
      motivo: 'Revisión de la herida y cambio de vendaje',
      mascotaNombre: 'Luna',
      propietarioNombre: 'Ana Torres',
      consultorioNombre: 'Consultorio 1',
      veterinarioKeycloakId: 'yo',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ahoraProvider.overrideWithValue(hoy),
          clinicaIdProvider.overrideWithValue(1),
          sujetoProvider.overrideWithValue('yo'),
          rolesProvider.overrideWithValue(const ['veterinario']),
        ],
        child: MaterialApp(
          theme: VetcatTema.claro,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => abrirFichaDeCita(context, pendiente),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final boton in ['Confirmar', 'Reprogramar', 'Cancelar cita']) {
      await tester.ensureVisible(find.text(boton));
      await tester.pumpAndSettle();
      expect(find.text(boton).hitTestable(), findsOneWidget, reason: boton);
    }
  });

  testWidgets('la vista del personal ofrece la agenda y vuelve a pacientes', (
    tester,
  ) async {
    final e = Entorno()
      ..extra.addAll([
        repositorioDeAgendaProvider.overrideWithValue(agenda),
        ahoraProvider.overrideWithValue(hoy),
      ]);
    await e.entrar(tester);

    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('jueves 3 dic 2026'), findsOneWidget);

    await tester.tap(find.text('Pacientes'));
    await tester.pumpAndSettle();
    expect(find.text('jueves 3 dic 2026'), findsNothing);
  });
}
