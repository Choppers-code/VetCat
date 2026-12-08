import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/agenda/formulario_de_cita.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_agenda.dart';
import 'package:vetcat_app/features/agenda/repositorio_de_nueva_cita.dart';
import 'package:vetcat_app/features/propietarios/repositorio_de_propietarios.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

const luna = MascotaResponse(
  id: 9,
  propietarioId: 5,
  nombre: 'Luna',
  especie: Especie.gato,
  activo: true,
);
const rex = MascotaResponse(
  id: 10,
  propietarioId: 5,
  nombre: 'Rex',
  especie: Especie.perro,
  activo: false,
);
const ana = PropietarioResponse(
  id: 5,
  nombre: 'Ana Pérez',
  telefono: '5551234',
  activo: true,
);

class PropietariosFalso implements RepositorioDePropietarios {
  @override
  Future<Pagina<ResultadoDeBusqueda>> buscar(
    String texto, {
    int pagina = 0,
  }) async => const Pagina(
    contenido: [
      ResultadoDeBusqueda(propietario: ana, mascota: luna),
      ResultadoDeBusqueda(propietario: ana, mascota: rex),
      ResultadoDeBusqueda(propietario: ana),
    ],
    pagina: 0,
    tamano: 20,
    total: 3,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class NuevaCitaFalso implements RepositorioDeNuevaCita {
  List<FranjaDisponible> libres = [franja('09:00'), franja('09:30')];
  Object? alCrear;
  final consultasDeFranjas = <Map<String, Object?>>[];
  final creadas = <CitaRequest>[];
  final reprogramadas = <(int, CitaRequest)>[];

  static FranjaDisponible franja(String hora) => FranjaDisponible.fromJson({
    'inicio': '2026-12-04T$hora:00-06:00',
    'fin': '2026-12-04T$hora:00-06:00',
  });

  @override
  Future<List<ConsultorioResponse>> consultorios() async => const [
    ConsultorioResponse(id: 1, nombre: 'Sala 1', activo: true),
    ConsultorioResponse(id: 2, nombre: 'Cerrada', activo: false),
  ];

  @override
  Future<List<VeterinarioResponse>> veterinarios() async => const [
    VeterinarioResponse(
      id: 7,
      keycloakId: 'cedfdb1a-ad66-48ca-a5a4-26a8f784a1d8',
    ),
  ];

  @override
  Future<List<FranjaDisponible>> franjas({
    required String fecha,
    required int veterinarioId,
    required int consultorioId,
    required int duracionMinutos,
  }) async {
    consultasDeFranjas.add({
      'fecha': fecha,
      'veterinarioId': veterinarioId,
      'consultorioId': consultorioId,
      'duracionMinutos': duracionMinutos,
    });
    return libres;
  }

  @override
  Future<CitaResponse> crear(CitaRequest datos) async {
    creadas.add(datos);
    if (alCrear != null) throw alCrear!;
    return CitaResponse(
      id: 1,
      mascotaId: datos.mascotaId,
      veterinarioId: datos.veterinarioId,
      tipo: datos.tipo == TipoDeCitaRequest.domicilio
          ? TipoDeCita.domicilio
          : TipoDeCita.consultorio,
      inicio: DateTime.utc(2026, 12, 4, 9),
      fin: DateTime.utc(2026, 12, 4, 9, 30),
      estado: EstadoDeCita.pendiente,
    );
  }

  @override
  Future<CitaResponse> reprogramar(int id, CitaRequest datos) async {
    reprogramadas.add((id, datos));
    if (alCrear != null) throw alCrear!;
    return CitaResponse(
      id: 99,
      mascotaId: datos.mascotaId,
      veterinarioId: datos.veterinarioId,
      tipo: datos.tipo == TipoDeCitaRequest.domicilio
          ? TipoDeCita.domicilio
          : TipoDeCita.consultorio,
      inicio: DateTime.utc(2026, 12, 4, 9),
      fin: DateTime.utc(2026, 12, 4, 9, 30),
      estado: EstadoDeCita.pendiente,
    );
  }
}

void main() {
  late NuevaCitaFalso citas;
  bool? resultado;

  setUp(() {
    citas = NuevaCitaFalso();
    resultado = null;
  });

  Future<void> abrir(
    WidgetTester tester, {
    CitaResponse? original,
    bool visitasDomicilio = false,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeNuevaCitaProvider.overrideWithValue(citas),
          repositorioDePropietariosProvider.overrideWithValue(
            PropietariosFalso(),
          ),
          ahoraProvider.overrideWithValue(DateTime(2026, 12, 4, 8)),
          clinicaIdProvider.overrideWithValue(1),
          visitasDomicilioProvider.overrideWithValue(visitasDomicilio),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (contexto) => Scaffold(
              body: TextButton(
                onPressed: () async => resultado = await Navigator.of(contexto)
                    .push<bool>(
                      MaterialPageRoute(
                        builder: (_) => FormularioDeCita(original: original),
                      ),
                    ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> elegirMascota(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, 'luna');
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luna'));
    await tester.pumpAndSettle();
  }

  Future<void> elegirLugarYVeterinario(WidgetTester tester) async {
    await tester.tap(find.text('Consultorio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sala 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veterinario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veterinario 7').last);
    await tester.pumpAndSettle();
  }

  /// En domicilio el consultorio solo calcula la agenda: su selector cambia de
  /// etiqueta.
  Future<void> elegirBaseYVeterinario(WidgetTester tester) async {
    await tester.tap(find.text('Consultorio base para la agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sala 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veterinario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veterinario 7').last);
    await tester.pumpAndSettle();
  }

  Future<void> aDomicilio(WidgetTester tester) async {
    await tester.tap(find.text('Domicilio'));
    await tester.pumpAndSettle();
  }

  FilledButton botonCrear(WidgetTester tester) =>
      tester.widget(find.widgetWithText(FilledButton, 'Crear cita'));

  group('formulario de cita (#198)', () {
    testWidgets('pide 3 letras y solo ofrece mascotas activas', (tester) async {
      await abrir(tester);

      await tester.enterText(find.byType(TextField).first, 'lu');
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pump();
      expect(
        find.text('Escribe al menos 3 letras para buscar.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField).first, 'luna');
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Rex'), findsNothing); // de baja
    });

    testWidgets('el botón Día muestra la fecha dd/MM/yyyy, no ISO', (
      tester,
    ) async {
      await abrir(tester);

      expect(find.text('04/12/2026'), findsOneWidget);
      expect(find.text('2026-12-04'), findsNothing);
    });

    testWidgets('sin franja elegida no se puede crear', (tester) async {
      await abrir(tester);
      await elegirMascota(tester);
      expect(botonCrear(tester).onPressed, isNull);
    });

    testWidgets('con consultorio y veterinario pide las franjas del día', (
      tester,
    ) async {
      await abrir(tester);
      await elegirLugarYVeterinario(tester);

      expect(citas.consultasDeFranjas.single, {
        'fecha': '2026-12-04',
        'veterinarioId': 7,
        'consultorioId': 1,
        'duracionMinutos': 30,
      });
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.text('Cerrada'), findsNothing); // consultorio dado de baja
    });

    testWidgets('cambiar la duración vuelve a pedir las franjas', (
      tester,
    ) async {
      await abrir(tester);
      await elegirLugarYVeterinario(tester);
      await tester.tap(find.text('60 min'));
      await tester.pumpAndSettle();

      expect(citas.consultasDeFranjas.last['duracionMinutos'], 60);
    });

    testWidgets('sin franjas lo dice', (tester) async {
      citas.libres = [];
      await abrir(tester);
      await elegirLugarYVeterinario(tester);
      expect(find.text('No hay horarios libres ese día.'), findsOneWidget);
    });

    testWidgets('crea la cita con la hora de la franja y vuelve', (
      tester,
    ) async {
      await abrir(tester);
      await elegirMascota(tester);
      await elegirLugarYVeterinario(tester);
      await tester.tap(find.text('09:30'));
      await tester.enterText(find.byType(TextField).last, 'Vacuna anual');
      await tester.pump();
      await tester.tap(find.text('Crear cita'));
      await tester.pumpAndSettle();

      final c = citas.creadas.single;
      expect(c.inicio, '2026-12-04T09:30:00-06:00'); // con su desplazamiento
      expect(c.toJson(), {
        'mascotaId': 9,
        'veterinarioId': 7,
        'tipo': 'CONSULTORIO',
        'consultorioId': 1,
        'inicio': '2026-12-04T09:30:00-06:00',
        'duracionMinutos': 30,
        'motivo': 'Vacuna anual',
      });
      expect(resultado, isTrue);
      expect(find.text('Nueva cita'), findsNothing);
    });

    testWidgets(
      'si otra persona tomó la franja (409) lo dice y las pide de nuevo',
      (tester) async {
        await abrir(tester);
        await elegirMascota(tester);
        await elegirLugarYVeterinario(tester);
        await tester.tap(find.text('09:00'));
        await tester.pump();
        citas
          ..alCrear = errorDeApi(409, 'Ese horario ya está ocupado.')
          ..libres = [NuevaCitaFalso.franja('09:30')];
        await tester.tap(find.text('Crear cita'));
        await tester.pumpAndSettle();

        expect(find.text('Ese horario ya está ocupado.'), findsOneWidget);
        expect(find.text('09:00'), findsNothing);
        expect(find.text('09:30'), findsOneWidget);
        expect(citas.consultasDeFranjas, hasLength(2));
        expect(botonCrear(tester).onPressed, isNull); // hay que elegir otra
        expect(resultado, isNull);
      },
    );

    testWidgets('un 422 de horario muestra el mensaje del backend', (
      tester,
    ) async {
      await abrir(tester);
      await elegirMascota(tester);
      await elegirLugarYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pump();
      citas.alCrear = errorDeApi(
        422,
        'La cita está fuera del horario efectivo del consultorio',
      );

      await tester.tap(find.text('Crear cita'));
      await tester.pumpAndSettle();

      expect(
        find.text('La cita está fuera del horario efectivo del consultorio'),
        findsOneWidget,
      );
      expect(find.text('Nueva cita'), findsOneWidget);
    });
  });

  group('citas a domicilio (AGE-016)', () {
    testWidgets('sin visitas_domicilio el tipo no aparece', (tester) async {
      await abrir(tester);

      expect(find.text('Domicilio'), findsNothing);
    });

    testWidgets('con visitas_domicilio se ofrece el tipo', (tester) async {
      await abrir(tester, visitasDomicilio: true);

      expect(find.text('Domicilio'), findsOneWidget);
    });

    testWidgets('a domicilio pide dirección y no manda consultorio', (
      tester,
    ) async {
      await abrir(tester, visitasDomicilio: true);
      await elegirMascota(tester);
      await aDomicilio(tester);
      await elegirBaseYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pump();

      expect(botonCrear(tester).onPressed, isNull); // falta la dirección

      await tester.enterText(
        find.widgetWithText(TextField, 'Dirección de la visita'),
        'Calle 1 # 2-3',
      );
      await tester.pump();
      expect(botonCrear(tester).onPressed, isNotNull);

      await tester.tap(find.text('Crear cita'));
      await tester.pumpAndSettle();

      final c = citas.creadas.single;
      expect(c.tipo, TipoDeCitaRequest.domicilio);
      expect(c.direccion, 'Calle 1 # 2-3');
      expect(c.consultorioId, isNull);
      expect(c.toJson().containsKey('consultorioId'), isFalse);
      expect(c.toJson()['direccion'], 'Calle 1 # 2-3');
    });

    testWidgets('un 422 del plan se muestra con el mensaje del sobre', (
      tester,
    ) async {
      await abrir(tester, visitasDomicilio: true);
      await elegirMascota(tester);
      await aDomicilio(tester);
      await elegirBaseYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Dirección de la visita'),
        'Calle 1',
      );
      await tester.pump();
      citas.alCrear = errorDeApi(
        422,
        'El plan de la clínica no incluye visitas a domicilio',
      );

      await tester.tap(find.text('Crear cita'));
      await tester.pumpAndSettle();

      expect(
        find.text('El plan de la clínica no incluye visitas a domicilio'),
        findsOneWidget,
      );
      expect(citas.creadas, hasLength(1));
    });
  });

  group('reprogramar una cita (AGE-006)', () {
    final original = CitaResponse(
      id: 41,
      mascotaId: 9,
      veterinarioId: 7,
      tipo: TipoDeCita.consultorio,
      consultorioId: 1,
      inicio: DateTime(2026, 12, 4, 10),
      fin: DateTime(2026, 12, 4, 10, 30),
      estado: EstadoDeCita.confirmada,
      motivo: 'Vacuna anual',
      mascotaNombre: 'Luna',
    );

    testWidgets('parte de la cita: mascota fija y franjas ya pedidas', (
      tester,
    ) async {
      await abrir(tester, original: original);

      expect(find.text('Reprogramar cita'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Mascota o propietario'), findsNothing);
      expect(find.text('Vacuna anual'), findsOneWidget);
      expect(citas.consultasDeFranjas.single, {
        'fecha': '2026-12-04',
        'veterinarioId': 7,
        'consultorioId': 1,
        'duracionMinutos': 30,
      });
      expect(find.text('09:00'), findsOneWidget);
    });

    testWidgets('guarda con el id de la original y vuelve', (tester) async {
      await abrir(tester, original: original);

      await tester.tap(find.text('09:30'));
      await tester.pump();
      await tester.tap(find.text('Reprogramar'));
      await tester.pumpAndSettle();

      final (id, datos) = citas.reprogramadas.single;
      expect(id, 41);
      expect(datos.mascotaId, 9);
      expect(datos.inicio, '2026-12-04T09:30:00-06:00');
      expect(citas.creadas, isEmpty);
      expect(resultado, isTrue);
    });

    testWidgets('si la franja se ocupó (409) lo dice y no cierra', (
      tester,
    ) async {
      await abrir(tester, original: original);
      await tester.tap(find.text('09:00'));
      await tester.pump();
      citas.alCrear = errorDeApi(409, 'Ese horario ya está ocupado.');

      await tester.tap(find.text('Reprogramar'));
      await tester.pumpAndSettle();

      expect(find.text('Ese horario ya está ocupado.'), findsOneWidget);
      expect(find.text('Reprogramar cita'), findsOneWidget);
      expect(resultado, isNull);
    });

    testWidgets('un consultorio dado de baja no rompe y hay que elegir otro', (
      tester,
    ) async {
      await abrir(tester, original: original.copyWith(consultorioId: 2));

      expect(tester.takeException(), isNull);
      expect(find.text('Reprogramar cita'), findsOneWidget);
      // Sin consultorio válido el botón de guardar sigue apagado.
      final boton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Reprogramar'),
      );
      expect(boton.onPressed, isNull);
    });

    final aDomicilio = original.copyWith(
      tipo: TipoDeCita.domicilio,
      consultorioId: null,
      direccion: 'Calle 1 # 2-3',
    );

    testWidgets('una cita a domicilio parte en Domicilio con su dirección', (
      tester,
    ) async {
      await abrir(tester, original: aDomicilio, visitasDomicilio: true);

      expect(find.text('Reprogramar cita'), findsOneWidget);
      expect(find.text('Calle 1 # 2-3'), findsOneWidget);
      // Sin consultorio base no hay franjas que pedir.
      expect(citas.consultasDeFranjas, isEmpty);

      await elegirBaseYVeterinario(tester);
      await tester.tap(find.text('09:00'));
      await tester.pump();
      await tester.tap(find.text('Reprogramar'));
      await tester.pumpAndSettle();

      final (id, datos) = citas.reprogramadas.single;
      expect(id, 41);
      expect(datos.tipo, TipoDeCitaRequest.domicilio);
      expect(datos.direccion, 'Calle 1 # 2-3');
      expect(datos.consultorioId, isNull);
      expect(datos.toJson().containsKey('consultorioId'), isFalse);
    });

    testWidgets(
      'sin visitas_domicilio una cita a domicilio se guarda en consultorio',
      (tester) async {
        await abrir(tester, original: aDomicilio);

        expect(find.text('Domicilio'), findsNothing);
        expect(
          find.textContaining('no incluye visitas a domicilio'),
          findsOneWidget,
        );

        await elegirLugarYVeterinario(tester);
        await tester.tap(find.text('09:00'));
        await tester.pump();
        await tester.tap(find.text('Reprogramar'));
        await tester.pumpAndSettle();

        final (_, datos) = citas.reprogramadas.single;
        expect(datos.tipo, TipoDeCitaRequest.consultorio);
        expect(datos.consultorioId, 1);
        expect(datos.direccion, isNull);
      },
    );
  });
}
