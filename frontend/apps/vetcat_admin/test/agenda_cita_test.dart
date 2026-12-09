import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_configuracion.dart';
import 'package:vetcat_admin/features/agenda/dialogo_de_cita.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'agenda_apoyo.dart';
import 'apoyo.dart';

const _luna = MascotaResponse(
  id: 7,
  propietarioId: 3,
  nombre: 'Luna',
  especie: Especie.gato,
  activo: true,
);

void main() {
  late Entorno e;
  late AgendaFalsa agenda;
  setUp(() {
    e = Entorno();
    agenda = AgendaFalsa(e);
    agenda.encontradas = [(mascota: _luna, propietario: 'Marta Ruiz')];
  });

  final dialogo = find.byType(DialogoDeCita);
  Finder enDialogo(Finder f) => find.descendant(of: dialogo, matching: f);

  Future<void> nuevaCita(WidgetTester tester) async {
    await tester.tap(find.text('Nueva cita'));
    await tester.pumpAndSettle();
  }

  Future<void> elegirLuna(WidgetTester tester) async {
    await tester.enterText(
      enDialogo(find.widgetWithText(TextField, 'Mascota o propietario')),
      'lun',
    );
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    await tester.tap(enDialogo(find.text('Luna')));
    await tester.pumpAndSettle();
  }

  testWidgets('crea una cita en una franja libre y vuelve a pedir la agenda', (
    tester,
  ) async {
    await abrirAgenda(tester, e, agenda);
    final consultasAntes = agenda.consultas.length;
    await nuevaCita(tester);

    // Un solo consultorio y un solo veterinario: se eligen solos y se piden
    // las franjas del día abierto en la agenda.
    expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 1, 1, 30));
    expect(find.widgetWithText(ChoiceChip, '10:00'), findsOneWidget);

    await elegirLuna(tester);
    expect(agenda.busquedas, ['lun']);
    expect(enDialogo(find.text('Gato · Marta Ruiz')), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '11:00'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo (opcional)'),
      'Vacuna anual',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Crear cita'));
    await tester.pumpAndSettle();

    expect(agenda.creadas.single, {
      'mascotaId': 7,
      'veterinarioId': 1,
      'tipo': 'CONSULTORIO',
      'consultorioId': 1,
      // La hora viaja tal como la mandó la franja, con su desplazamiento.
      'inicio': '2026-12-08T11:00:00-06:00',
      'duracionMinutos': 30,
      'motivo': 'Vacuna anual',
    });
    expect(dialogo, findsNothing);
    expect(find.text('Cita creada.'), findsOneWidget);
    expect(agenda.consultas.length, greaterThan(consultasAntes));
  });

  testWidgets('sin mascota y franja no se puede crear', (tester) async {
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);

    bool habilitado() => tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Crear cita'))
        .enabled;
    expect(habilitado(), isFalse);
    await elegirLuna(tester);
    expect(habilitado(), isFalse);
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pumpAndSettle();
    expect(habilitado(), isTrue);
  });

  testWidgets('la búsqueda pide 3 letras', (tester) async {
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);
    await tester.enterText(
      enDialogo(find.widgetWithText(TextField, 'Mascota o propietario')),
      'lu',
    );
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();

    expect(find.text('Escribe al menos 3 letras para buscar.'), findsOneWidget);
    expect(agenda.busquedas, isEmpty);
  });

  testWidgets('día, duración y veterinario vuelven a pedir las franjas', (
    tester,
  ) async {
    e.configuracion.listaDeVeterinarios = [
      const Veterinario(id: 1, keycloakId: 'a', nombre: 'Dra. Ana'),
      const Veterinario(id: 2, keycloakId: 'b', nombre: 'Dr. Beto'),
    ];
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);
    // Con dos veterinarios hay que elegir: todavía no hay franjas.
    expect(agenda.pedidasDeFranjas, isEmpty);
    expect(
      find.text('Elige día, consultorio y veterinario para ver los horarios.'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<int>, 'Veterinario'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dr. Beto').last);
    await tester.pumpAndSettle();
    expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 2, 1, 30));

    await tester.tap(find.widgetWithText(ChoiceChip, '45 min'));
    await tester.pumpAndSettle();
    expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 2, 1, 45));

    final dia = enDialogo(find.widgetWithText(TextField, 'Día'));
    await tester.enterText(dia, '2026-12-10');
    await tester.pumpAndSettle();
    expect(agenda.pedidasDeFranjas.last, ('2026-12-10', 2, 1, 45));

    final pedidas = agenda.pedidasDeFranjas.length;
    await tester.enterText(dia, '2026-02-31');
    await tester.pumpAndSettle();
    expect(find.text('Usa AAAA-MM-DD.'), findsOneWidget);
    await tester.enterText(dia, '2026-12-07');
    await tester.pumpAndSettle();
    expect(find.text('Elige hoy o un día posterior.'), findsOneWidget);
    expect(agenda.pedidasDeFranjas.length, pedidas);
    expect(find.widgetWithText(ChoiceChip, '10:00'), findsNothing);
  });

  testWidgets('sin franjas libres lo dice', (tester) async {
    agenda.libres = [];
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);

    expect(find.text('No hay horarios libres ese día.'), findsOneWidget);
  });

  testWidgets('un 409 muestra el mensaje y vuelve a pedir las franjas', (
    tester,
  ) async {
    agenda.erroresAlGuardar.add(
      errorDeApi(409, 'El veterinario ya tiene una cita en ese horario'),
    );
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);
    await elegirLuna(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pumpAndSettle();
    final pedidas = agenda.pedidasDeFranjas.length;
    agenda.libres = [agenda.libres.last];

    await tester.tap(find.widgetWithText(FilledButton, 'Crear cita'));
    await tester.pumpAndSettle();

    expect(dialogo, findsOneWidget);
    expect(
      find.text('El veterinario ya tiene una cita en ese horario'),
      findsOneWidget,
    );
    expect(agenda.pedidasDeFranjas.length, pedidas + 1);
    expect(find.widgetWithText(ChoiceChip, '10:00'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, '11:00'), findsOneWidget);
  });

  testWidgets('un 500 al guardar no muestra el texto crudo', (tester) async {
    agenda.erroresAlGuardar.add(errorDeApi(500, 'SQLException en citas'));
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);
    await elegirLuna(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Crear cita'));
    await tester.pumpAndSettle();

    expect(dialogo, findsOneWidget);
    expect(find.textContaining('SQLException'), findsNothing);
  });

  testWidgets('a domicilio pide dirección y no manda consultorio', (
    tester,
  ) async {
    await abrirAgenda(
      tester,
      e,
      agenda,
      funciones: const ['visitas_domicilio'],
    );
    await nuevaCita(tester);
    await elegirLuna(tester);
    await tester.tap(find.text('Domicilio'));
    await tester.pumpAndSettle();
    expect(find.text('Consultorio base para la agenda'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pumpAndSettle();
    final crear = find.widgetWithText(FilledButton, 'Crear cita');
    expect(tester.widget<FilledButton>(crear).enabled, isFalse);

    await tester.enterText(
      find.widgetWithText(TextField, 'Dirección de la visita'),
      'Calle 5 #20',
    );
    await tester.pumpAndSettle();
    await tester.tap(crear);
    await tester.pumpAndSettle();

    final enviada = agenda.creadas.single;
    expect(enviada['tipo'], 'DOMICILIO');
    expect(enviada['direccion'], 'Calle 5 #20');
    expect(enviada.containsKey('consultorioId'), isFalse);
  });

  testWidgets('sin visitas a domicilio no se ofrece el tipo', (tester) async {
    await abrirAgenda(tester, e, agenda);
    await nuevaCita(tester);

    expect(find.text('Tipo de cita'), findsNothing);
  });

  testWidgets('reprograma con la mascota fija y la duración original', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        5,
        inicio: DateTime.utc(2026, 12, 8, 9),
        minutos: 20,
        motivo: 'Control',
      ),
    ];
    await abrirAgenda(tester, e, agenda);
    await tester.tap(find.byTooltip('Reprogramar'));
    await tester.pumpAndSettle();

    expect(find.text('Reprogramar cita'), findsOneWidget);
    expect(enDialogo(find.text('Luna')), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Mascota o propietario'),
      findsNothing,
    );
    expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 1, 1, 20));
    expect(find.widgetWithText(ChoiceChip, '20 min'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '11:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reprogramar'));
    await tester.pumpAndSettle();

    final (id, datos) = agenda.reprogramadas.single;
    expect(id, 5);
    expect(datos['mascotaId'], 7);
    expect(datos['inicio'], '2026-12-08T11:00:00-06:00');
    expect(datos['duracionMinutos'], 20);
    expect(datos['motivo'], 'Control');
    expect(
      find.text('Cita reprogramada: la nueva queda pendiente.'),
      findsOneWidget,
    );
  });

  testWidgets('una cita de un día pasado se reprograma desde hoy', (
    tester,
  ) async {
    agenda.citas = [
      cita(
        5,
        inicio: DateTime.utc(2026, 12, 7, 9),
        estado: EstadoDeCita.noAsistio,
      ),
    ];
    await abrirAgenda(tester, e, agenda);
    await tester.tap(find.byTooltip('Anterior día'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Reprogramar'));
    await tester.pumpAndSettle();

    expect(agenda.pedidasDeFranjas.last.$1, '2026-12-08');
  });

  testWidgets('atendidas y canceladas no se reprograman', (tester) async {
    agenda.citas = [
      cita(
        1,
        inicio: DateTime.utc(2026, 12, 8, 9),
        estado: EstadoDeCita.atendida,
      ),
      cita(
        2,
        inicio: DateTime.utc(2026, 12, 8, 10),
        estado: EstadoDeCita.cancelada,
      ),
      cita(
        3,
        inicio: DateTime.utc(2026, 12, 8, 11),
        estado: EstadoDeCita.pendiente,
      ),
    ];
    await abrirAgenda(tester, e, agenda);

    expect(find.byTooltip('Reprogramar'), findsOneWidget);
  });

  testWidgets('un veterinario solo agenda y reprograma en la suya', (
    tester,
  ) async {
    e.configuracion.listaDeVeterinarios = [
      const Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana'),
      const Veterinario(id: 2, keycloakId: 'beto', nombre: 'Dr. Beto'),
    ];
    agenda.citas = [
      cita(
        1,
        inicio: DateTime.utc(2026, 12, 8, 9),
        veterinarioKeycloakId: 'ana',
      ),
      cita(
        2,
        inicio: DateTime.utc(2026, 12, 8, 10),
        veterinarioId: 2,
        veterinarioKeycloakId: 'beto',
        veterinario: 'Dr. Beto',
      ),
    ];
    await abrirAgenda(
      tester,
      e,
      agenda,
      roles: ['veterinario'],
      sujeto: 'beto',
    );

    // Solo la cita propia ofrece reprogramar.
    expect(find.byTooltip('Reprogramar'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byTooltip('Reprogramar')).dy,
      greaterThan(tester.getTopLeft(find.text('10:00 – 10:30')).dy),
    );

    await nuevaCita(tester);
    // Su agenda es la única opción, así que se elige sola.
    expect(agenda.pedidasDeFranjas.last, ('2026-12-08', 2, 1, 30));
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<int>, 'Veterinario'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dra. Ana'), findsNothing);
  });

  testWidgets('recepción agenda para cualquier veterinario', (tester) async {
    e.configuracion.listaDeVeterinarios = [
      const Veterinario(id: 1, keycloakId: 'ana', nombre: 'Dra. Ana'),
      const Veterinario(id: 2, keycloakId: 'beto', nombre: 'Dr. Beto'),
    ];
    agenda.citas = [
      cita(
        1,
        inicio: DateTime.utc(2026, 12, 8, 9),
        veterinarioKeycloakId: 'ana',
      ),
      cita(
        2,
        inicio: DateTime.utc(2026, 12, 8, 10),
        veterinarioKeycloakId: 'beto',
      ),
    ];
    await abrirAgenda(tester, e, agenda, roles: ['recepcionista']);

    expect(find.byTooltip('Reprogramar'), findsNWidgets(2));
    await nuevaCita(tester);
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<int>, 'Veterinario'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dra. Ana'), findsWidgets);
    expect(find.text('Dr. Beto'), findsWidgets);
  });

  test('leerDia acepta solo fechas reales en AAAA-MM-DD', () {
    expect(leerDia('2026-12-31'), DateTime.utc(2026, 12, 31));
    expect(leerDia('2026-02-31'), isNull);
    expect(leerDia('31/12/2026'), isNull);
    expect(leerDia('2026-1-5'), isNull);
  });
}
