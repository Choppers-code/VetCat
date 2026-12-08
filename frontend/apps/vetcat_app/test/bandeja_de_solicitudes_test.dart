import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/bandeja_de_solicitudes.dart';
import 'package:vetcat_app/features/agenda/ficha_de_cita.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_solicitudes.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/sesion/tokens_de_identidad.dart';
import 'package:vetcat_core/vetcat_core.dart';
import 'package:vetcat_ui/vetcat_ui.dart';

import 'agenda_test.dart' show AgendaFalsa, cita;
import 'apoyo.dart';

/// Cambios de estado en memoria: confirmar quita la cita de las pendientes,
/// como haría el backend.
class SolicitudesFalsas implements RepositorioDeSolicitudes {
  SolicitudesFalsas(this.agenda);

  final AgendaFalsa agenda;
  Object? error;
  final confirmadas = <int>[];
  final sinAsistir = <int>[];
  final canceladas = <(int, String)>[];

  @override
  Future<CitaResponse> confirmar(int id) async {
    if (error != null) throw error!;
    confirmadas.add(id);
    final original = agenda.citas.firstWhere((c) => c.id == id);
    agenda.citas = [
      for (final c in agenda.citas)
        if (c.id == id) c.copyWith(estado: EstadoDeCita.confirmada) else c,
    ];
    return original.copyWith(estado: EstadoDeCita.confirmada);
  }

  @override
  Future<CitaResponse> cancelar(int id, String motivo) async {
    if (error != null) throw error!;
    canceladas.add((id, motivo));
    final original = agenda.citas.firstWhere((c) => c.id == id);
    agenda.citas = [
      for (final c in agenda.citas)
        if (c.id == id) c.copyWith(estado: EstadoDeCita.cancelada) else c,
    ];
    return original.copyWith(estado: EstadoDeCita.cancelada);
  }

  @override
  Future<CitaResponse> marcarNoAsistio(int id) async {
    if (error != null) throw error!;
    sinAsistir.add(id);
    return agenda.citas.firstWhere((c) => c.id == id);
  }
}

/// Confirmar espera a que la prueba libere la respuesta.
class SolicitudesLentas extends SolicitudesFalsas {
  SolicitudesLentas(super.agenda);

  final respuesta = Completer<void>();

  @override
  Future<CitaResponse> confirmar(int id) async {
    await respuesta.future;
    return super.confirmar(id);
  }
}

String _jwtCon(Map<String, Object?> carga) {
  String parte(Object? o) => base64Url.encode(utf8.encode(jsonEncode(o)));
  return '${parte({'alg': 'none'})}.${parte(carga)}.firma';
}

void main() {
  // Jueves 3 de diciembre de 2026.
  final hoy = DateTime(2026, 12, 3, 9);
  late AgendaFalsa agenda;
  late SolicitudesFalsas solicitudes;

  setUp(() {
    agenda = AgendaFalsa();
    solicitudes = SolicitudesFalsas(agenda);
  });

  Future<void> abrir(
    WidgetTester tester, {
    Widget home = const BandejaDeSolicitudes(),
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeAgendaProvider.overrideWithValue(agenda),
          repositorioDeSolicitudesProvider.overrideWithValue(solicitudes),
          ahoraProvider.overrideWithValue(hoy),
          clinicaIdProvider.overrideWithValue(1),
          sujetoProvider.overrideWithValue('yo'),
          rolesProvider.overrideWithValue(roles),
        ],
        child: MaterialApp(theme: VetcatTema.claro, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('el sujeto sale del token de acceso, y un token ilegible no rompe', () {
    TokensDeIdentidad con(String acceso) => TokensDeIdentidad(
      acceso: acceso,
      refresco: null,
      idToken: null,
      vence: DateTime(2030),
    );
    expect(con(_jwtCon({'sub': 'abc-123'})).sujeto, 'abc-123');
    expect(con(_jwtCon({'otro': 1})).sujeto, isNull);
    expect(con('acceso').sujeto, isNull);
    expect(con('a.%%%.c').sujeto, isNull);
  });

  testWidgets('lista solo las pendientes, la más próxima primero', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        2,
        DateTime(2026, 12, 8, 10),
        estado: EstadoDeCita.pendiente,
        mascotaNombre: 'Rocky',
      ),
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        mascotaNombre: 'Luna',
      ),
      cita(
        3,
        DateTime(2026, 12, 5, 9),
        estado: EstadoDeCita.confirmada,
        mascotaNombre: 'Toby',
      ),
    ];
    await abrir(tester);

    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Rocky'), findsOneWidget);
    expect(find.text('Toby'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Luna')).dy,
      lessThan(tester.getTopLeft(find.text('Rocky')).dy),
    );
  });

  testWidgets('sin pendientes lo dice', (tester) async {
    await abrir(tester);

    expect(
      find.textContaining('No hay solicitudes por confirmar'),
      findsOneWidget,
    );
  });

  testWidgets('solo la cita del usuario lleva el botón de confirmar', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        veterinarioKeycloakId: 'yo',
      ),
      cita(
        2,
        DateTime(2026, 12, 4, 11),
        estado: EstadoDeCita.pendiente,
        veterinarioId: 5,
        veterinarioKeycloakId: 'otro',
      ),
    ];
    await abrir(tester);

    expect(find.text('Confirmar'), findsOneWidget);
    expect(find.text('Veterinario 5'), findsOneWidget);
  });

  testWidgets('un rol que no es veterinario no ve el botón', (tester) async {
    agenda.citas = [
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        veterinarioKeycloakId: 'yo',
      ),
    ];
    await abrir(tester, roles: const ['recepcionista']);

    expect(find.text('Confirmar'), findsNothing);
  });

  testWidgets('confirmar quita la cita de la bandeja sin recargar', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        mascotaNombre: 'Luna',
        veterinarioKeycloakId: 'yo',
      ),
    ];
    await abrir(tester);

    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(solicitudes.confirmadas, [1]);
    expect(find.text('Luna'), findsNothing);
    expect(
      find.textContaining('No hay solicitudes por confirmar'),
      findsOneWidget,
    );
  });

  testWidgets('un 409 muestra el mensaje del backend y deja la cita', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        mascotaNombre: 'Luna',
        veterinarioKeycloakId: 'yo',
      ),
    ];
    solicitudes.error = errorDeApi(
      409,
      'No se puede realizar la transición desde el estado CANCELADA',
    );
    await abrir(tester);

    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('desde el estado CANCELADA'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
  });

  testWidgets('un 403 no enseña el texto crudo del backend', (tester) async {
    agenda.citas = [
      cita(
        1,
        DateTime(2026, 12, 4, 9),
        estado: EstadoDeCita.pendiente,
        veterinarioKeycloakId: 'yo',
      ),
    ];
    solicitudes.error = errorDeApi(403, 'La cita pertenece a otro veterinario');
    await abrir(tester);

    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('pertenece a otro'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets(
    'la ficha deja marcar la inasistencia de una cita que ya empezó',
    (tester) async {
      agenda.citas = [
        cita(
          7,
          DateTime.utc(2026, 12, 3, 8),
          estado: EstadoDeCita.confirmada,
          veterinarioKeycloakId: 'yo',
        ),
      ];
      await abrir(
        tester,
        home: Scaffold(body: FichaDeCita(cita: agenda.citas[0])),
      );

      await tester.tap(find.text('No asistió'));
      await tester.pumpAndSettle();

      expect(solicitudes.sinAsistir, [7]);
    },
  );

  testWidgets('la ficha no ofrece la inasistencia de una cita futura', (
    tester,
  ) async {
    agenda.citas = [
      // Una hora después de `hoy`. Va en `DateTime.utc`, como la entrega
      // `InstanteEnHoraLocal`, y `hoy` es local: fuera de UTC no se pueden
      // comparar directo (#511).
      cita(
        7,
        DateTime.utc(2026, 12, 3, 10),
        estado: EstadoDeCita.confirmada,
        veterinarioKeycloakId: 'yo',
      ),
    ];
    await abrir(
      tester,
      home: Scaffold(body: FichaDeCita(cita: agenda.citas[0])),
    );

    expect(find.text('No asistió'), findsNothing);
  });

  testWidgets(
    'cerrar la ficha mientras se confirma no rompe ni avisa de error',
    (tester) async {
      final lentas = SolicitudesLentas(agenda);
      solicitudes = lentas;
      agenda.citas = [
        cita(
          5,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          veterinarioKeycloakId: 'yo',
        ),
      ];
      await abrir(
        tester,
        home: Scaffold(body: FichaDeCita(cita: agenda.citas[0])),
      );

      await tester.tap(find.text('Confirmar'));
      await tester.pump();
      // La hoja se cierra antes de que el backend responda.
      await tester.pumpWidget(
        MaterialApp(theme: VetcatTema.claro, home: const Scaffold()),
      );
      lentas.respuesta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(lentas.confirmadas, [5]);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  group('reprogramar desde la ficha', () {
    Future<void> fichaDe(WidgetTester tester, CitaResponse c) async {
      agenda.citas = [c];
      await abrir(
        tester,
        home: Scaffold(body: FichaDeCita(cita: c)),
      );
    }

    for (final estado in [
      EstadoDeCita.pendiente,
      EstadoDeCita.confirmada,
      EstadoDeCita.noAsistio,
    ]) {
      testWidgets('la cita ${estado.name} y propia lo ofrece', (tester) async {
        await fichaDe(
          tester,
          cita(
            3,
            DateTime(2026, 12, 4, 9),
            estado: estado,
            veterinarioKeycloakId: 'yo',
          ),
        );

        expect(find.text('Reprogramar'), findsOneWidget);
      });
    }

    for (final estado in [EstadoDeCita.atendida, EstadoDeCita.cancelada]) {
      testWidgets('la cita ${estado.name} no lo ofrece', (tester) async {
        await fichaDe(
          tester,
          cita(
            3,
            DateTime(2026, 12, 4, 9),
            estado: estado,
            veterinarioKeycloakId: 'yo',
          ),
        );

        expect(find.text('Reprogramar'), findsNothing);
      });
    }

    testWidgets('la cita de otro veterinario no lo ofrece', (tester) async {
      await fichaDe(
        tester,
        cita(
          3,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          veterinarioKeycloakId: 'otro',
        ),
      );

      expect(find.text('Reprogramar'), findsNothing);
    });

    testWidgets('una cita a domicilio también lo ofrece', (tester) async {
      await fichaDe(
        tester,
        cita(
          3,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          veterinarioKeycloakId: 'yo',
        ).copyWith(
          tipo: TipoDeCita.domicilio,
          consultorioId: null,
          direccion: 'Calle 1',
        ),
      );

      expect(find.text('Reprogramar'), findsOneWidget);
      expect(find.text('Dirección: Calle 1'), findsOneWidget);
    });

    testWidgets('abre el formulario con la cita', (tester) async {
      await fichaDe(
        tester,
        cita(
          3,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          veterinarioKeycloakId: 'yo',
        ),
      );

      await tester.tap(find.text('Reprogramar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Reprogramar cita'), findsOneWidget);
    });
  });

  group('cancelar desde la ficha (AGE-007)', () {
    CitaResponse propia({
      EstadoDeCita estado = EstadoDeCita.confirmada,
      String? dueno = 'yo',
    }) => cita(
      3,
      DateTime(2026, 12, 4, 9),
      estado: estado,
      veterinarioKeycloakId: dueno,
    );

    Future<void> fichaDe(WidgetTester tester, CitaResponse c) async {
      agenda.citas = [c];
      await abrir(
        tester,
        home: Scaffold(body: FichaDeCita(cita: c)),
      );
    }

    final botonCancelar = find.widgetWithText(OutlinedButton, 'Cancelar cita');
    final confirmar = find.widgetWithText(FilledButton, 'Cancelar cita');

    for (final estado in [
      EstadoDeCita.pendiente,
      EstadoDeCita.confirmada,
      EstadoDeCita.noAsistio,
    ]) {
      testWidgets('la cita ${estado.name} y propia lo ofrece', (tester) async {
        await fichaDe(tester, propia(estado: estado));

        expect(botonCancelar, findsOneWidget);
      });
    }

    for (final estado in [EstadoDeCita.atendida, EstadoDeCita.cancelada]) {
      testWidgets('la cita ${estado.name} no lo ofrece', (tester) async {
        await fichaDe(tester, propia(estado: estado));

        expect(botonCancelar, findsNothing);
      });
    }

    testWidgets('la cita de otro veterinario no lo ofrece', (tester) async {
      await fichaDe(tester, propia(dueno: 'otro'));

      expect(botonCancelar, findsNothing);
    });

    testWidgets('sin motivo no se puede confirmar', (tester) async {
      await fichaDe(tester, propia());

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);
    });

    testWidgets('con motivo cancela y manda el texto recortado', (
      tester,
    ) async {
      await fichaDe(tester, propia());

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        '  El veterinario enfermó ',
      );
      await tester.pump();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();

      expect(solicitudes.canceladas, [(3, 'El veterinario enfermó')]);
    });

    testWidgets('un 409 al rechazar en la bandeja muestra el mensaje', (
      tester,
    ) async {
      agenda.citas = [
        cita(
          1,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          mascotaNombre: 'Luna',
          veterinarioKeycloakId: 'yo',
        ),
      ];
      solicitudes.error = errorDeApi(409, 'La cita ya fue cancelada.');
      await abrir(tester);

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sin cupo');
      await tester.pump();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();

      expect(find.text('La cita ya fue cancelada.'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('volver no cancela nada', (tester) async {
      await fichaDe(tester, propia());

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();

      expect(solicitudes.canceladas, isEmpty);
    });

    testWidgets('un 409 muestra el mensaje del backend', (tester) async {
      solicitudes.error = errorDeApi(409, 'La cita ya fue cancelada.');
      await fichaDe(tester, propia());

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Motivo');
      await tester.pump();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();

      expect(find.text('La cita ya fue cancelada.'), findsOneWidget);
    });

    testWidgets('desde la bandeja rechaza una solicitud de cita', (
      tester,
    ) async {
      agenda.citas = [
        cita(
          1,
          DateTime(2026, 12, 4, 9),
          estado: EstadoDeCita.pendiente,
          mascotaNombre: 'Luna',
          veterinarioKeycloakId: 'yo',
        ),
      ];
      await abrir(tester);

      await tester.tap(botonCancelar);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sin cupo ese día');
      await tester.pump();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();

      expect(solicitudes.canceladas, [(1, 'Sin cupo ese día')]);
      expect(find.text('Luna'), findsNothing);
    });
  });
}
