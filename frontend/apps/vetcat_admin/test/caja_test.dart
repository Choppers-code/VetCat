import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/features/caja/caja.dart';

import 'apoyo.dart';
import 'caja_apoyo.dart';

void main() {
  late Entorno entorno;
  late RepositorioDeCajaFalso caja;
  setUp(() {
    entorno = Entorno();
    caja = RepositorioDeCajaFalso();
  });

  testWidgets('sin la función ventas no se muestra la caja', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          miPlanProvider.overrideWith(
            (ref) async => planDeClinica(funciones: const ['reportes']),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: PantallaDeCaja())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('La caja no está incluida en el plan de tu clínica.'),
      findsOneWidget,
    );
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('sin turno_caja se oculta la pestaña del turno', (tester) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      funciones: const ['ventas'],
      funcionesDelPlan: const ['ventas'],
    );

    expect(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Turno de caja'),
      ),
      findsNothing,
    );
  });

  testWidgets('el administrador crea un concepto con precio exacto', (
    tester,
  ) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await abrirPestana(tester, 'Conceptos');
    expect(find.text('Consulta'), findsOneWidget);

    await tester.tap(find.text('Nuevo concepto'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Baño',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio'),
      '150.50',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final creado = caja.conceptosCreados.single;
    expect(creado.nombre, 'Baño');
    expect(creado.precio, const Dinero.centavos(15050));
  });

  testWidgets('crea un borrador y lo cobra con folio y cambio', (tester) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);

    await tester.tap(find.text('Nuevo ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consulta · \$250.00').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();

    expect(caja.ticketsAbiertos.single.lineas.single.cantidad, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrador #2'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo recibido'),
      '500',
    );
    await tester.pump();
    expect(find.text('Cambio: \$250.00'), findsOneWidget);

    await tester.tap(find.text('Cobrar y emitir folio'));
    await tester.pumpAndSettle();

    expect(caja.cobros.single.$2, const Dinero.centavos(50000));
    Finder enElDialogo(Finder hallado) =>
        find.descendant(of: find.byType(AlertDialog), matching: hallado);
    expect(enElDialogo(find.text('Ticket #7')), findsOneWidget);
    expect(enElDialogo(find.text('Pagado')), findsOneWidget);
    expect(enElDialogo(find.text('Cambio: \$250.00')), findsOneWidget);
  });

  testWidgets('con efectivo insuficiente no cobra', (tester) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await tester.tap(find.text('Borrador #1'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo recibido'),
      '100',
    );
    await tester.pump();
    expect(find.text('Faltan \$150.00 para cubrir el total.'), findsOneWidget);

    await tester.tap(find.text('Cobrar y emitir folio'));
    await tester.pump();
    expect(find.text('El efectivo no cubre el total.'), findsOneWidget);
    expect(caja.cobros, isEmpty);
  });

  testWidgets('cancela un ticket pagado con motivo obligatorio', (
    tester,
  ) async {
    caja.fichas[1] = ticketDePrueba(
      1,
      folio: 7,
      estado: 'PAGADO',
      recibido: const Dinero.centavos(50000),
      cambio: const Dinero.centavos(25000),
    );
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await tester.tap(find.text('Ticket #7'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancelar ticket'));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar ticket'),
          )
          .last,
    );
    await tester.pump();
    expect(find.text('El motivo es obligatorio.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Cobro equivocado',
    );
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar ticket'),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(caja.cancelaciones.single, (1, 'Cobro equivocado'));
  });

  testWidgets('muestra el rechazo de cancelar en un turno cerrado', (
    tester,
  ) async {
    caja.fichas[1] = ticketDePrueba(1, folio: 7, estado: 'PAGADO');
    caja.errorAlCancelar = errorDeApi(422, 'El turno de caja ya está cerrado');
    await abrirCaja(tester, entorno: entorno, caja: caja);
    await tester.tap(find.text('Ticket #7'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar ticket'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Devolución',
    );
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar ticket'),
          )
          .last,
    );
    await tester.pumpAndSettle();

    expect(find.text('El turno de caja ya está cerrado'), findsOneWidget);
  });

  testWidgets('recepción cierra el turno y ve la diferencia del arqueo', (
    tester,
  ) async {
    caja.turnoActual = turnoDePrueba(1);
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );
    await abrirPestana(tester, 'Turno de caja');
    expect(find.text('Turno #1'), findsOneWidget);
    expect(find.text('Abierto'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Efectivo contado'),
      '1300',
    );
    await tester.tap(find.text('Cerrar turno'));
    await tester.pumpAndSettle();

    expect(caja.turnosCerrados.single, const Dinero.centavos(130000));
    expect(find.text('Esperado (fondo + cobros)'), findsOneWidget);
    expect(find.text('\$1,250.00'), findsOneWidget);
    expect(find.text('\$50.00'), findsOneWidget);
    expect(find.textContaining('Sobrante'), findsOneWidget);
  });

  testWidgets('recepción no ve acciones de administrador', (tester) async {
    caja.fichas[1] = ticketDePrueba(1, folio: 7, estado: 'PAGADO');
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );

    await abrirPestana(tester, 'Conceptos');
    expect(find.text('Nuevo concepto'), findsNothing);

    await abrirPestana(tester, 'Tickets');
    await tester.tap(find.text('Ticket #7'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelar ticket'), findsNothing);
  });

  testWidgets('un 403 muestra el texto fijo de la consola', (tester) async {
    caja.errorAlListarTickets = errorDeApi(403, 'detalle interno');
    await abrirCaja(tester, entorno: entorno, caja: caja);

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
  });
}
