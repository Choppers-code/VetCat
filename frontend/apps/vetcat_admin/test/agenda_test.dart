import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/datos/repositorio_de_agenda.dart';
import 'package:vetcat_admin/features/agenda/agenda.dart';
import 'package:vetcat_admin/navegacion/destinos.dart';
import 'package:vetcat_admin/navegacion/permisos.dart';
import 'package:vetcat_admin/sesion/controlador_de_sesion.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

/// Martes 8 de diciembre de 2026, 10:00 en el navegador.
final _ahora = DateTime(2026, 12, 8, 10);

class AgendaFalsa implements RepositorioDeAgenda {
  AgendaFalsa(this.e);

  final Entorno e;
  List<CitaResponse> citas = [];
  Object? error;

  /// Clínica activa, rango y filtros de cada consulta.
  final consultas = <(int, RangoDeAgenda, int?, int?)>[];

  @override
  Future<List<CitaResponse>> consultar(
    RangoDeAgenda rango, {
    int? veterinarioId,
    int? consultorioId,
  }) async {
    consultas.add((
      e.sesiones.aperturas.last,
      rango,
      veterinarioId,
      consultorioId,
    ));
    if (error != null) throw error!;
    return citas;
  }
}

CitaResponse cita(
  int id, {
  required DateTime inicio,
  int minutos = 30,
  EstadoDeCita estado = EstadoDeCita.confirmada,
  TipoDeCita tipo = TipoDeCita.consultorio,
  String? mascota = 'Luna',
  String? propietario = 'Marta Ruiz',
  String? veterinario = 'Dra. Ana',
  String? consultorio = 'Consultorio 1',
  String? motivo,
}) => CitaResponse(
  id: id,
  mascotaId: 7,
  veterinarioId: 1,
  tipo: tipo,
  consultorioId: tipo == TipoDeCita.consultorio ? 1 : null,
  inicio: inicio,
  fin: inicio.add(Duration(minutes: minutos)),
  estado: estado,
  motivo: motivo,
  mascotaNombre: mascota,
  propietarioNombre: propietario,
  consultorioNombre: consultorio,
  veterinarioNombre: veterinario,
);

void main() {
  late Entorno e;
  late AgendaFalsa agenda;
  setUp(() {
    e = Entorno();
    agenda = AgendaFalsa(e);
  });

  final enMenu = find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text('Agenda'),
  );

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['clinica_admin'],
    int clinicas = 1,
  }) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    e.auth.alProcesar = SesionFalsa(rolesDePrueba: roles.toSet());
    e.sesiones.lista = [
      for (var i = 1; i <= clinicas; i++) clinica(i, roles: roles),
    ];
    for (var i = 1; i <= clinicas; i++) {
      e.sesiones.alAbrir[i] = sesionDe(i, roles: roles);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...e.overrides,
          repositorioDeAgendaProvider.overrideWithValue(agenda),
          relojDeAgendaProvider.overrideWithValue(() => _ahora),
        ],
        child: const VetcatAdmin(),
      ),
    );
    await tester.pumpAndSettle();
    if (clinicas > 1) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Clínicas'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar').first);
      await tester.pumpAndSettle();
    }
    if (enMenu.evaluate().isNotEmpty) {
      await tester.tap(enMenu);
      await tester.pumpAndSettle();
    }
  }

  Future<void> elegir(WidgetTester tester, String campo, String opcion) async {
    await tester.tap(find.widgetWithText(DropdownButtonFormField<int?>, campo));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  testWidgets('el día de hoy con hora, mascota, veterinario, lugar y estado', (
    tester,
  ) async {
    agenda.citas = [
      cita(2, inicio: DateTime.utc(2026, 12, 8, 11), motivo: 'Vacuna'),
      cita(
        1,
        inicio: DateTime.utc(2026, 12, 8, 9),
        estado: EstadoDeCita.pendiente,
        tipo: TipoDeCita.domicilio,
        mascota: 'Toby',
        propietario: 'Luis Gómez',
      ),
    ];
    await abrir(tester);

    expect(find.text('martes 8 dic 2026'), findsOneWidget);
    expect(find.text('2 citas'), findsOneWidget);
    expect(find.text('09:00 – 09:30'), findsOneWidget);
    expect(find.text('Toby · Luis Gómez'), findsOneWidget);
    expect(find.text('Dra. Ana · A domicilio'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Luna · Marta Ruiz'), findsOneWidget);
    expect(find.text('Dra. Ana · Consultorio 1'), findsOneWidget);
    expect(find.text('Vacuna'), findsOneWidget);
    expect(find.text('Confirmada'), findsOneWidget);
    // Ordenadas por hora aunque el backend las mande en otro orden.
    expect(
      tester.getTopLeft(find.text('09:00 – 09:30')).dy,
      lessThan(tester.getTopLeft(find.text('11:00 – 11:30')).dy),
    );

    final (clinicaId, rango, vet, consultorio) = agenda.consultas.last;
    expect(clinicaId, 1);
    expect(rango.desde, DateTime.utc(2026, 12, 8));
    expect(rango.hasta, DateTime.utc(2026, 12, 9));
    expect((vet, consultorio), (null, null));
  });

  testWidgets('sin nombres muestra los identificadores', (tester) async {
    agenda.citas = [
      cita(
        1,
        inicio: DateTime.utc(2026, 12, 8, 9),
        estado: EstadoDeCita.cancelada,
        mascota: null,
        propietario: null,
        veterinario: null,
        consultorio: null,
      ),
    ];
    await abrir(tester);

    expect(find.text('1 cita'), findsOneWidget);
    expect(find.text('Mascota 7'), findsOneWidget);
    expect(find.text('Veterinario 1 · Consultorio'), findsOneWidget);
    expect(find.text('Cancelada'), findsOneWidget);
  });

  testWidgets('la semana pide de lunes a lunes y reparte por día', (
    tester,
  ) async {
    agenda.citas = [
      cita(1, inicio: DateTime.utc(2026, 12, 7, 9)),
      cita(2, inicio: DateTime.utc(2026, 12, 10, 16), mascota: 'Toby'),
    ];
    await abrir(tester);
    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();

    expect(find.text('7 – 13 dic 2026'), findsOneWidget);
    final (_, rango, _, _) = agenda.consultas.last;
    expect(rango.desde, DateTime.utc(2026, 12, 7));
    expect(rango.hasta, DateTime.utc(2026, 12, 14));
    for (final dia in ['lun 7', 'mar 8', 'jue 10', 'dom 13']) {
      expect(find.text(dia), findsOneWidget);
    }
    expect(find.text('Sin citas'), findsNWidgets(5));
    // Cada cita cae dentro de la columna de su día.
    final lunes = tester.getCenter(find.text('lun 7')).dx;
    final ancho = tester.getCenter(find.text('mar 8')).dx - lunes;
    final jueves = tester.getCenter(find.text('jue 10')).dx;
    expect(tester.getCenter(find.text('Luna')).dx, closeTo(lunes, ancho / 2));
    expect(tester.getCenter(find.text('Toby')).dx, closeTo(jueves, ancho / 2));
  });

  testWidgets('se mueve por días y semanas y vuelve a hoy', (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Siguiente día'));
    await tester.pumpAndSettle();
    expect(find.text('miércoles 9 dic 2026'), findsOneWidget);
    expect(agenda.consultas.last.$2.desde, DateTime.utc(2026, 12, 9));

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Anterior semana'));
    await tester.pumpAndSettle();
    expect(find.text('30 nov – 6 dic 2026'), findsOneWidget);
    expect(agenda.consultas.last.$2.desde, DateTime.utc(2026, 11, 30));

    await tester.tap(find.text('Hoy'));
    await tester.pumpAndSettle();
    expect(find.text('7 – 13 dic 2026'), findsOneWidget);
  });

  testWidgets('filtra por veterinario y consultorio', (tester) async {
    e.configuracion.listaDeVeterinarios = [
      const Veterinario(id: 1, keycloakId: 'a', nombre: 'Dra. Ana'),
      const Veterinario(id: 2, keycloakId: 'b'),
    ];
    await abrir(tester);

    await elegir(tester, 'Veterinario', 'Veterinario 2');
    expect(agenda.consultas.last.$3, 2);
    expect(find.text('No hay citas este día con estos filtros.'), findsOne);

    await elegir(tester, 'Consultorio', 'Consultorio 1');
    expect((agenda.consultas.last.$3, agenda.consultas.last.$4), (2, 1));

    await elegir(tester, 'Veterinario', 'Todos');
    expect((agenda.consultas.last.$3, agenda.consultas.last.$4), (null, 1));
  });

  testWidgets('día vacío sin filtros', (tester) async {
    await abrir(tester);

    expect(find.text('No hay citas este día.'), findsOneWidget);
  });

  testWidgets('un error muestra texto fijo y reintenta', (tester) async {
    agenda.error = errorDeApi(500, 'NullPointerException en CitasService');
    await abrir(tester);

    expect(find.textContaining('NullPointerException'), findsNothing);
    expect(find.text('Reintentar'), findsOneWidget);

    agenda.error = null;
    agenda.citas = [cita(1, inicio: DateTime.utc(2026, 12, 8, 9))];
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Luna · Marta Ruiz'), findsOneWidget);
  });

  for (final rol in ['recepcionista', 'veterinario']) {
    testWidgets('$rol también ve la agenda', (tester) async {
      await abrir(tester, roles: [rol]);

      expect(enMenu, findsOneWidget);
      expect(find.text('martes 8 dic 2026'), findsOneWidget);
    });
  }

  test('la guarda deja la agenda a sus tres roles', () {
    ConSesion conRoles(List<String> roles) => ConSesion(
      identidad: SesionFalsa(rolesDePrueba: roles.toSet()),
      clinicas: [clinica(1, roles: roles)],
      clinica: sesionDe(1, roles: roles),
    );
    final agendaUri = Uri.parse(Rutas.agenda);

    for (final rol in rolesDeAgenda) {
      expect(redirigir(conRoles([rol]), agendaUri), isNull);
    }
    expect(redirigir(conRoles(['cliente']), agendaUri), Rutas.sinPermiso);
    // La recepción sigue sin entrar al resto del área de la clínica.
    expect(
      redirigir(conRoles(['recepcionista']), Uri.parse(Rutas.personal)),
      Rutas.sinPermiso,
    );
  });

  testWidgets('otra clínica empieza en hoy, sin filtros y pide su agenda', (
    tester,
  ) async {
    await abrir(tester, clinicas: 2);
    await elegir(tester, 'Consultorio', 'Consultorio 1');
    await tester.tap(find.byTooltip('Siguiente día'));
    await tester.pumpAndSettle();
    expect(agenda.consultas.last.$1, 1);

    await tester.tap(find.text('Cambiar de clínica'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar').last);
    await tester.pumpAndSettle();
    await tester.tap(enMenu);
    await tester.pumpAndSettle();

    final (clinicaId, rango, vet, consultorio) = agenda.consultas.last;
    expect(clinicaId, 2);
    expect(rango.desde, DateTime.utc(2026, 12, 8));
    expect((vet, consultorio), (null, null));
    expect(find.text('martes 8 dic 2026'), findsOneWidget);
  });
}
