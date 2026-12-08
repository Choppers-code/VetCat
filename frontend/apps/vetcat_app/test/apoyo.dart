import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_app/features/notificaciones/repositorio_de_notificaciones.dart';
import 'package:vetcat_app/features/sesion/almacen_de_clinica.dart';
import 'package:vetcat_app/features/sesion/controlador_de_clinica.dart';
import 'package:vetcat_app/features/sesion/repositorio_de_sesion.dart';
import 'package:vetcat_app/main.dart';
import 'package:vetcat_app/sesion/almacen_de_tokens.dart';
import 'package:vetcat_app/sesion/autenticador.dart';
import 'package:vetcat_app/sesion/controlador_de_sesion.dart';
import 'package:vetcat_app/sesion/tokens_de_identidad.dart';
import 'package:vetcat_core/vetcat_core.dart';

TokensDeIdentidad tokens({
  Duration vida = const Duration(minutes: 5),
  String? refresco = 'refresco',
}) => TokensDeIdentidad(
  acceso: 'acceso',
  refresco: refresco,
  idToken: 'id',
  vence: DateTime.now().add(vida),
);

ClinicaDelUsuario clinica(
  int id, {
  String estado = 'ACTIVA',
  List<String> roles = const ['veterinario'],
}) => ClinicaDelUsuario(
  id: id,
  nombre: 'Clínica $id',
  estado: estado,
  roles: roles,
);

SesionResponse sesionDe(
  int id, {
  String token = 'token-clinica',
  List<String> roles = const ['veterinario'],
  // Por defecto el plan incluye el portal: las pruebas de la vista de cliente
  // no tienen que repetirlo. Las del plan sin portal lo vacían.
  List<String> funciones = const ['portal_cliente'],
}) => SesionResponse(
  token: token,
  clinicaId: id,
  nombre: 'Clínica $id',
  roles: roles,
  funciones: funciones,
);

ErrorDeApi errorDeApi(int estado, String mensaje) => ErrorDeApi(
  tipo: ErrorDeApi.tipoPorEstado(estado),
  mensaje: mensaje,
  codigoHttp: estado,
);

class AlmacenEnMemoria implements AlmacenDeTokens {
  AlmacenEnMemoria([this.guardado]);
  TokensDeIdentidad? guardado;

  @override
  Future<TokensDeIdentidad?> leer() async => guardado;
  @override
  Future<void> guardar(TokensDeIdentidad t) async => guardado = t;
  @override
  Future<void> borrar() async => guardado = null;
}

class AlmacenDeClinicaFalso implements AlmacenDeClinica {
  int? id;

  @override
  Future<int?> leer() async => id;
  @override
  Future<void> guardar(int clinicaId) async => id = clinicaId;
  @override
  Future<void> borrar() async => id = null;
}

class AutenticadorFalso implements Autenticador {
  Object? alIniciar; // TokensDeIdentidad, null (cancelar) o un error.
  Object? alRenovar;
  Object? alCerrar;
  String? idTokenAlCerrar;
  int cierres = 0;
  int renovaciones = 0;
  int inicios = 0;

  @override
  Future<TokensDeIdentidad?> iniciar() async {
    inicios++;
    final r = alIniciar;
    if (r is TokensDeIdentidad?) return r;
    throw r;
  }

  @override
  Future<TokensDeIdentidad?> renovar(String refresco) async {
    renovaciones++;
    final r = alRenovar;
    if (r is TokensDeIdentidad?) return r;
    throw r;
  }

  @override
  Future<void> cerrar(String? idToken) async {
    cierres++;
    idTokenAlCerrar = idToken;
    if (alCerrar != null) throw alCerrar!;
  }
}

/// Repositorio sin red: lo que se prepara es lo que responde.
class RepositorioFalso implements RepositorioDeSesion {
  List<ClinicaDelUsuario> lista = [clinica(1)];
  Object? alListar; // un error, o null para devolver [lista].
  final Map<int, Object> alAbrir = {}; // SesionResponse o un error.
  final List<int> aperturas = [];
  final List<String> canjes = [];
  Object? alCanjear; // un error, o null para canjear bien.

  @override
  Future<List<ClinicaDelUsuario>> clinicas() async {
    if (alListar != null) throw alListar!;
    return lista;
  }

  @override
  Future<String> canjear(String codigo) async {
    canjes.add(codigo);
    if (alCanjear != null) throw alCanjear!;
    return 'Clínica 1';
  }

  @override
  Future<SesionResponse> abrir(int clinicaId) async {
    aperturas.add(clinicaId);
    final r = alAbrir[clinicaId] ?? sesionDe(clinicaId);
    if (r is SesionResponse) return r;
    throw r;
  }
}

/// Bandeja en memoria: pagina como el backend y marcar avisos como leídos
/// cambia la lista y el contador.
class NotificacionesFalsas implements RepositorioDeNotificaciones {
  List<Notificacion> lista = [];
  Object? error;
  Object? errorAlMarcar;

  /// Tamaño de página; por defecto, el máximo de la API.
  int porPagina = limiteDeBandeja;

  /// Ids `antesDe` de cada página pedida (`null` en la primera).
  final pedidos = <int?>[];

  /// Si no es null, cada página espera a que se complete (doble toque).
  Completer<void>? espera;

  /// Sustituye el troceado por defecto; sirve para devolver duplicados.
  PaginaDeNotificaciones Function(int? antesDe)? responder;

  final leidas = <int>[];
  int marcarTodas = 0;

  @override
  Future<PaginaDeNotificaciones> bandeja({int? antesDe}) async {
    pedidos.add(antesDe);
    if (error != null) throw error!;
    final espera = this.espera;
    if (espera != null) await espera.future;
    final responder = this.responder;
    if (responder != null) return responder(antesDe);
    final pendientes = antesDe == null
        ? lista
        : [for (final a in lista) if (a.id < antesDe) a];
    final pagina = pendientes.take(porPagina).toList();
    return PaginaDeNotificaciones(
      notificaciones: pagina,
      hayMas: pendientes.length > pagina.length,
    );
  }

  @override
  Future<int> noLeidas() async {
    if (error != null) throw error!;
    return lista.where((a) => !a.leida).length;
  }

  @override
  Future<void> marcarLeida(int id) async {
    if (errorAlMarcar != null) throw errorAlMarcar!;
    leidas.add(id);
    lista = [for (final a in lista) a.id == id ? leida(a) : a];
  }

  @override
  Future<void> marcarTodasLeidas() async {
    if (error != null) throw error!;
    marcarTodas++;
    lista = [for (final a in lista) leida(a)];
  }

  static Notificacion leida(Notificacion a) => Notificacion(
    id: a.id,
    titulo: a.titulo,
    texto: a.texto,
    leida: true,
    creadaEn: a.creadaEn,
    referenciaTipo: a.referenciaTipo,
    referenciaId: a.referenciaId,
  );
}

/// Aviso de prueba con texto general.
Notificacion aviso(
  int id,
  String titulo, {
  bool leida = false,
  String? referenciaTipo,
}) => Notificacion(
  id: id,
  titulo: titulo,
  texto: 'Revisa la app para ver el detalle.',
  leida: leida,
  creadaEn: DateTime(2026, 12, 8, 9, 5),
  referenciaTipo: referenciaTipo,
  referenciaId: referenciaTipo == null ? null : 7,
);

/// Todo lo que una prueba de sesión necesita, ya conectado.
class Entorno {
  final almacen = AlmacenEnMemoria();
  final ultima = AlmacenDeClinicaFalso();
  final auth = AutenticadorFalso();
  final repositorio = RepositorioFalso();
  final notificaciones = NotificacionesFalsas();

  /// Sustituciones propias de cada prueba.
  final List<Override> extra = [];

  List<Override> get overrides => [
    almacenProvider.overrideWithValue(almacen),
    almacenDeClinicaProvider.overrideWithValue(ultima),
    autenticadorProvider.overrideWithValue(auth),
    repositorioDeSesionProvider.overrideWithValue(repositorio),
    repositorioDeNotificacionesProvider.overrideWithValue(notificaciones),
    ...extra,
  ];

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const VetcatApp()),
    );
    await tester.pumpAndSettle();
  }

  /// Inicia sesión desde la pantalla de acceso.
  Future<void> entrar(WidgetTester tester) async {
    auth.alIniciar = tokens();
    await abrir(tester);
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
  }

  /// Inicia sesión y abre Pacientes desde la barra de la vista profesional.
  Future<void> entrarAPacientes(WidgetTester tester) async {
    await entrar(tester);
    await irAPacientes(tester);
  }
}

/// Abre Pacientes desde la barra de la vista profesional.
Future<void> irAPacientes(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Pacientes'),
    ),
  );
  await tester.pumpAndSettle();
}

final menu = find.byWidgetPredicate((w) => w is PopupMenuButton);

Future<void> tocarMenu(WidgetTester tester, String opcion) async {
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion));
  await tester.pumpAndSettle();
}
