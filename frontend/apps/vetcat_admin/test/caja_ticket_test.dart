import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';
import 'package:vetcat_admin/features/caja/descarga.dart';

import 'apoyo.dart';
import 'caja_apoyo.dart';

void main() {
  late Entorno entorno;
  late RepositorioDeCajaFalso caja;
  setUp(() {
    entorno = Entorno();
    caja = RepositorioDeCajaFalso();
  });

  testWidgets('crea un borrador con una línea', (tester) async {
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

    final peticion = caja.ticketsAbiertos.single;
    expect(peticion.lineas.single.conceptoId, 1);
    expect(peticion.lineas.single.cantidad, 1);
  });

  testWidgets('recepción cobra con folio, cambio y comprobante', (
    tester,
  ) async {
    await abrirCaja(
      tester,
      entorno: entorno,
      caja: caja,
      roles: const {'recepcionista'},
    );
    await tester.tap(find.text('Borrador #1'));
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

    await tester.tap(find.text('Comprobante PDF'));
    await tester.pumpAndSettle();

    expect(caja.comprobantes.single, 1);
    expect(descargasDePrueba.last.nombre, 'comprobante-7.pdf');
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

  testWidgets('un 403 muestra el texto fijo de la consola', (tester) async {
    caja.errorAlListarTickets = errorDeApi(403, 'detalle interno');
    await abrirCaja(tester, entorno: entorno, caja: caja);

    expect(find.text('No tienes permiso para hacer esto.'), findsOneWidget);
  });
}
