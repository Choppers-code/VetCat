import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/expediente/compartidor_de_pdf.dart';
import 'package:vetcat_app/features/expediente/pantalla_de_consulta.dart';
import 'package:vetcat_app/features/expediente/repositorio_de_expediente.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';
import 'apoyo_expediente.dart';

ConsultaVersionResponse versionCon({
  int numero = 2,
  String? motivo = 'Vómito',
  double? pesoKg = 4.5,
  double? temperaturaC = 38.5,
  String? anamnesis = 'Decaimiento',
  String? exploracion = 'Abdomen doloroso',
  List<String> diagnosticos = const ['Gastritis'],
  List<String> tratamientos = const ['Dieta blanda'],
  List<String> notas = const ['Volver en una semana'],
  List<MedicamentoResponse> medicamentos = const [
    MedicamentoResponse(
      nombre: 'Omeprazol',
      dosis: '5 mg',
      frecuencia: 'cada 12 h',
      duracion: '7 días',
    ),
  ],
}) => ConsultaVersionResponse(
  numero: numero,
  motivo: motivo,
  pesoKg: pesoKg,
  temperaturaC: temperaturaC,
  anamnesis: anamnesis,
  exploracion: exploracion,
  diagnosticos: diagnosticos,
  tratamientos: tratamientos,
  notas: notas,
  medicamentos: medicamentos,
);

ConsultaResponse consultaCon({
  EstadoDeConsulta estado = EstadoDeConsulta.abierta,
  ConsultaVersionResponse? version,
}) => ConsultaResponse(
  id: 5,
  mascotaId: 9,
  estado: estado,
  abiertaEn: DateTime.utc(2026, 12, 3, 16, 30),
  version: version ?? versionCon(),
);

void main() {
  late ExpedienteFalso expediente;
  late CompartidorFalso compartidor;
  setUp(() {
    expediente = ExpedienteFalso()..contenido = consultaCon();
    compartidor = CompartidorFalso();
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<String> roles = const ['veterinario'],
  }) async {
    tester.view.physicalSize = const Size(800, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositorioDeExpedienteProvider.overrideWithValue(expediente),
          compartidorDePdfProvider.overrideWithValue(compartidor),
          rolesProvider.overrideWithValue(roles),
          clinicaIdProvider.overrideWithValue(1),
        ],
        child: const MaterialApp(home: PantallaDeConsulta(consultaId: 5)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirVersiones(WidgetTester tester) async {
    await tester.tap(find.text('Versiones'));
    await tester.pumpAndSettle();
  }

  group('versiones (EXP-006)', () {
    setUp(() {
      expediente.versionesLista = [
        ConsultaVersionResumenResponse(
          numero: 3,
          creadaEn: DateTime.utc(2026, 12, 3, 17),
          camposCambiados: const ['motivo'],
        ),
        ConsultaVersionResumenResponse(
          numero: 2,
          creadaEn: DateTime.utc(2026, 12, 3, 16),
          camposCambiados: const ['diagnosticos', 'medicamentos'],
        ),
      ];
    });

    testWidgets('las lista de la más reciente a la más antigua', (
      tester,
    ) async {
      await abrir(tester);
      await abrirVersiones(tester);

      expect(expediente.versionesLeidas, [5]);
      expect(find.text('Versión 3'), findsOneWidget);
      expect(find.text('Versión 2'), findsOneWidget);
      expect(find.textContaining('Cambió: motivo'), findsOneWidget);
      expect(
        find.textContaining('Cambió: diagnosticos, medicamentos'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Versión 3')).dy,
        lessThan(tester.getTopLeft(find.text('Versión 2')).dy),
      );
    });

    testWidgets('al tocar una muestra su contenido completo sin editar', (
      tester,
    ) async {
      expediente.versionContenido = versionCon();
      await abrir(tester);
      await abrirVersiones(tester);
      await tester.tap(find.text('Versión 2'));
      await tester.pumpAndSettle();

      expect(expediente.versionesDetalleLeidas, [(consultaId: 5, numero: 2)]);
      expect(find.text('Motivo: Vómito'), findsOneWidget);
      expect(find.text('Peso (kg): 4.5'), findsOneWidget);
      expect(find.text('Temperatura (°C): 38.5'), findsOneWidget);
      expect(find.text('Anamnesis: Decaimiento'), findsOneWidget);
      expect(find.text('Exploración: Abdomen doloroso'), findsOneWidget);
      expect(find.text('• Gastritis'), findsOneWidget);
      expect(find.text('• Dieta blanda'), findsOneWidget);
      expect(find.text('• Volver en una semana'), findsOneWidget);
      expect(find.text('Omeprazol'), findsOneWidget);
      expect(find.text('5 mg · cada 12 h · 7 días'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Guardar versión'), findsNothing);
    });

    testWidgets('la administración puede leerlas y el detalle no edita', (
      tester,
    ) async {
      expediente.versionContenido = versionCon();
      await abrir(tester, roles: const ['clinica_admin']);
      await abrirVersiones(tester);
      await tester.tap(find.text('Versión 2'));
      await tester.pumpAndSettle();

      expect(find.text('Motivo: Vómito'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Guardar versión'), findsNothing);
      expect(find.text('Cerrar consulta'), findsNothing);
    });
  });

  group('receta en PDF (EXP-009)', () {
    testWidgets('se pide una vez y se comparte con el nombre correcto', (
      tester,
    ) async {
      expediente
        ..contenido = consultaCon(estado: EstadoDeConsulta.cerrada)
        ..receta = Uint8List.fromList([1, 2, 3]);
      await abrir(tester);

      await tester.tap(find.text('Receta PDF'));
      await tester.pumpAndSettle();

      expect(expediente.recetasPedidas, 1);
      expect(compartidor.compartidos.single.nombre, 'receta-5.pdf');
      expect(compartidor.compartidos.single.bytes, expediente.receta);
    });

    testWidgets('un 409 muestra el mensaje y no comparte', (tester) async {
      expediente
        ..contenido = consultaCon(estado: EstadoDeConsulta.cerrada)
        ..errorAlReceta = errorDeApi(409, 'La consulta está abierta.');
      await abrir(tester);

      await tester.tap(find.text('Receta PDF'));
      await tester.pumpAndSettle();

      expect(find.text('La consulta está abierta.'), findsOneWidget);
      expect(compartidor.compartidos, isEmpty);
    });

    testWidgets('un 422 muestra el mensaje y no comparte', (tester) async {
      expediente
        ..contenido = consultaCon(estado: EstadoDeConsulta.cerrada)
        ..errorAlReceta = errorDeApi(422, 'No hay medicamentos.');
      await abrir(tester);

      await tester.tap(find.text('Receta PDF'));
      await tester.pumpAndSettle();

      expect(find.text('No hay medicamentos.'), findsOneWidget);
      expect(compartidor.compartidos, isEmpty);
    });

    testWidgets('una consulta abierta no ofrece la receta', (tester) async {
      await abrir(tester);

      expect(find.text('Receta PDF'), findsNothing);
    });

    testWidgets('una consulta cerrada sin medicamentos no la ofrece', (
      tester,
    ) async {
      expediente.contenido = consultaCon(
        estado: EstadoDeConsulta.cerrada,
        version: versionCon(medicamentos: const []),
      );
      await abrir(tester);

      expect(find.text('Receta PDF'), findsNothing);
    });
  });
}
