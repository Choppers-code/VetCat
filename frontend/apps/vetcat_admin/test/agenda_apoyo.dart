import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/repositorio_de_agenda.dart';
import 'package:vetcat_admin/features/agenda/agenda.dart';
import 'package:vetcat_core/vetcat_core.dart';

import 'apoyo.dart';

/// Martes 8 de diciembre de 2026, 10:00 en el navegador.
final ahoraDeAgenda = DateTime(2026, 12, 8, 10);

/// Entrada «Agenda» del menú lateral.
final enMenu = find.descendant(
  of: find.byType(NavigationRail),
  matching: find.text('Agenda'),
);

/// Token de acceso con solo el `sub`, para saber de quién es la sesión.
String tokenCon(String sujeto) {
  String parte(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${parte({'alg': 'none'})}.${parte({'sub': sujeto})}.firma';
}

FranjaDisponible franja(String inicio, String fin) =>
    FranjaDisponible.fromJson({'inicio': inicio, 'fin': fin});

class AgendaFalsa implements RepositorioDeAgenda {
  AgendaFalsa(this.e);

  final Entorno e;
  List<CitaResponse> citas = [];
  Object? error;

  /// Clínica activa, rango y filtros de cada consulta.
  final consultas = <(int, RangoDeAgenda, int?, int?)>[];

  List<FranjaDisponible> libres = [
    franja('2026-12-08T10:00:00-06:00', '2026-12-08T10:30:00-06:00'),
    franja('2026-12-08T11:00:00-06:00', '2026-12-08T11:30:00-06:00'),
  ];
  Object? errorDeFranjas;

  /// Fecha, veterinario, consultorio y duración de cada consulta de franjas.
  final pedidasDeFranjas = <(String, int, int, int)>[];

  List<MascotaParaCita> encontradas = [];
  final busquedas = <String>[];

  /// Errores que devuelven, en orden, los siguientes guardados.
  final erroresAlGuardar = <Object>[];
  final creadas = <Map<String, Object?>>[];
  final reprogramadas = <(int, Map<String, Object?>)>[];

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

  @override
  Future<List<FranjaDisponible>> franjas({
    required String fecha,
    required int veterinarioId,
    required int consultorioId,
    required int duracionMinutos,
  }) async {
    pedidasDeFranjas.add((
      fecha,
      veterinarioId,
      consultorioId,
      duracionMinutos,
    ));
    if (errorDeFranjas != null) throw errorDeFranjas!;
    return libres;
  }

  @override
  Future<List<MascotaParaCita>> buscarMascotas(String texto) async {
    busquedas.add(texto);
    return encontradas;
  }

  CitaResponse _guardada(Map<String, Object?> datos) {
    if (erroresAlGuardar.isNotEmpty) throw erroresAlGuardar.removeAt(0);
    return cita(99, inicio: DateTime.utc(2026, 12, 8, 10));
  }

  @override
  Future<CitaResponse> crear(CitaRequest datos) async {
    creadas.add(datos.toJson());
    return _guardada(datos.toJson());
  }

  final canceladas = <(int, String)>[];

  @override
  Future<CitaResponse> cancelar(int id, String motivo) async {
    canceladas.add((id, motivo));
    return _guardada({});
  }

  @override
  Future<CitaResponse> reprogramar(int id, CitaRequest datos) async {
    reprogramadas.add((id, datos.toJson()));
    return _guardada(datos.toJson());
  }
}

CitaResponse cita(
  int id, {
  required DateTime inicio,
  int minutos = 30,
  EstadoDeCita estado = EstadoDeCita.confirmada,
  TipoDeCita tipo = TipoDeCita.consultorio,
  int veterinarioId = 1,
  String? veterinarioKeycloakId = 'a',
  String? mascota = 'Luna',
  String? propietario = 'Marta Ruiz',
  String? veterinario = 'Dra. Ana',
  String? consultorio = 'Consultorio 1',
  String? direccion,
  String? motivo,
}) => CitaResponse(
  id: id,
  mascotaId: 7,
  veterinarioId: veterinarioId,
  tipo: tipo,
  consultorioId: tipo == TipoDeCita.consultorio ? 1 : null,
  direccion: direccion,
  inicio: inicio,
  fin: inicio.add(Duration(minutes: minutos)),
  estado: estado,
  motivo: motivo,
  mascotaNombre: mascota,
  propietarioNombre: propietario,
  consultorioNombre: consultorio,
  veterinarioNombre: veterinario,
  veterinarioKeycloakId: veterinarioKeycloakId,
);

/// Abre la consola en la agenda con [roles] en cada clínica. Con varias
/// clínicas entra en la primera.
Future<void> abrirAgenda(
  WidgetTester tester,
  Entorno e,
  AgendaFalsa agenda, {
  List<String> roles = const ['clinica_admin'],
  List<String> funciones = const ['ventas', 'reportes'],
  int clinicas = 1,
  String sujeto = 'usuario',
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  e.auth.alProcesar = SesionFalsa(
    rolesDePrueba: roles.toSet(),
    acceso: tokenCon(sujeto),
  );
  e.sesiones.lista = [
    for (var i = 1; i <= clinicas; i++) clinica(i, roles: roles),
  ];
  for (var i = 1; i <= clinicas; i++) {
    e.sesiones.alAbrir[i] = sesionDe(i, roles: roles, funciones: funciones);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...e.overrides,
        repositorioDeAgendaProvider.overrideWithValue(agenda),
        relojDeAgendaProvider.overrideWithValue(() => ahoraDeAgenda),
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
