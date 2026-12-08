import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';

import 'apoyo.dart';
import 'caja_apoyo.dart';

void main() {
  late Entorno entorno;
  late RepositorioDeCajaFalso caja;
  setUp(() {
    entorno = Entorno();
    caja = RepositorioDeCajaFalso();
  });

  Future<void> abrirTicketPagado(
    WidgetTester tester, {
    Set<String> roles = const {'clinica_admin'},
  }) async {
    caja.fichas[1] = ticketDePrueba(
      1,
      folio: 7,
      estado: 'PAGADO',
      recibido: const Dinero.centavos(50000),
      cambio: const Dinero.centavos(25000),
    );
    await abrirCaja(tester, entorno: entorno, caja: caja, roles: roles);
    await tester.tap(find.text('Ticket #7'));
    await tester.pumpAndSettle();
  }

  Future<void> confirmarCancelacion(WidgetTester tester) async {
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Cancelar ticket'),
          )
          .last,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cancela un ticket pagado con motivo obligatorio', (
    tester,
  ) async {
    await abrirTicketPagado(tester);
    await tester.tap(find.text('Cancelar ticket'));
    await tester.pumpAndSettle();

    await confirmarCancelacion(tester);
    expect(find.text('El motivo es obligatorio.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Cobro equivocado',
    );
    await confirmarCancelacion(tester);

    expect(caja.cancelaciones.single, (1, 'Cobro equivocado'));
  });

  testWidgets('recepción no puede cancelar', (tester) async {
    await abrirTicketPagado(tester, roles: const {'recepcionista'});

    expect(find.text('Cancelar ticket'), findsNothing);
  });

  testWidgets('muestra el rechazo de cancelar en un turno cerrado', (
    tester,
  ) async {
    caja.errorAlCancelar = errorDeApi(422, 'El turno de caja ya está cerrado');
    await abrirTicketPagado(tester);
    await tester.tap(find.text('Cancelar ticket'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Motivo'),
      'Devolución',
    );
    await confirmarCancelacion(tester);

    expect(find.text('El turno de caja ya está cerrado'), findsOneWidget);
  });

  testWidgets('consulta por fecha, folio y propietario con su total', (
    tester,
  ) async {
    caja.fichas[1] = ticketDePrueba(1, folio: 7, estado: 'PAGADO');
    await abrirCaja(tester, entorno: entorno, caja: caja);

    await tester.enterText(
      find.widgetWithText(TextField, 'Desde (AAAA-MM-DD)'),
      '2026-12-01',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Hasta (AAAA-MM-DD)'),
      '2026-12-31',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Folio'), '7');
    await tester.enterText(
      find.widgetWithText(TextField, 'Propietario (id)'),
      '3',
    );
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    final filtros = caja.filtrosPedidos.last;
    expect(filtros.desde, '2026-12-01');
    expect(filtros.hasta, '2026-12-31');
    expect(filtros.folio, 7);
    expect(filtros.propietarioId, 3);
    expect(find.text('\$250.00'), findsWidgets);
  });

  testWidgets('muestra el 422 del backend con una fecha inválida', (
    tester,
  ) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);
    caja.errorAlListarTickets = errorDeApi(
      422,
      'El rango de fechas no es válido',
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Desde (AAAA-MM-DD)'),
      '2026-12-31',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Hasta (AAAA-MM-DD)'),
      '2026-12-01',
    );
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(find.text('El rango de fechas no es válido'), findsOneWidget);
  });

  testWidgets('consulta tickets por estado', (tester) async {
    await abrirCaja(tester, entorno: entorno, caja: caja);

    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pagado').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(caja.filtrosPedidos.last.estado, 'PAGADO');
  });
}
