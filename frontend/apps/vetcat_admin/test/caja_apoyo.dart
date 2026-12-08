import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetcat_admin/app.dart';
import 'package:vetcat_admin/datos/modelos_de_caja.dart';
import 'package:vetcat_admin/datos/proveedores.dart';
import 'package:vetcat_admin/datos/repositorio_de_caja.dart';

import 'apoyo.dart';

Concepto concepto(
  int id,
  String nombre, {
  String tipo = 'SERVICIO',
  Dinero precio = const Dinero.centavos(25000),
  bool activo = true,
}) => Concepto(
  id: id,
  nombre: nombre,
  tipo: tipo,
  precio: precio,
  activo: activo,
);

Ticket ticketDePrueba(
  int id, {
  int? folio,
  String estado = 'BORRADOR',
  Dinero total = const Dinero.centavos(25000),
  Dinero? recibido,
  Dinero? cambio,
  int? propietarioId,
}) => Ticket(
  id: id,
  folio: folio,
  estado: estado,
  total: total,
  lineas: [
    LineaDeTicket(
      nombre: 'Consulta',
      cantidad: 1,
      precioUnitario: total,
      subtotal: total,
    ),
  ],
  recibido: recibido,
  cambio: cambio,
  propietarioId: propietarioId,
  consultaId: null,
  mascotaId: null,
);

CargoPendiente cargoDePrueba(
  int id, {
  String origen = 'VACUNA',
  String concepto = 'Vacuna antirrábica',
  Dinero importe = const Dinero.centavos(25000),
  int? mascotaId = 1,
  int? propietarioId = 1,
  String? creadoEn = '2026-12-07T10:30:00Z',
}) => CargoPendiente(
  id: id,
  estado: 'BORRADOR',
  origen: origen,
  conceptos: [
    ConceptoPendiente(
      nombre: concepto,
      cantidad: 1,
      precioUnitario: importe,
      subtotal: importe,
    ),
  ],
  importe: importe,
  mascotaId: mascotaId,
  propietarioId: propietarioId,
  creadoEn: creadoEn,
);

ResumenDeTicket resumen(Ticket t) => ResumenDeTicket(
  id: t.id,
  folio: t.folio,
  estado: t.estado,
  total: t.total,
  creadoEn: '2026-12-07T10:30:00Z',
  propietarioId: t.propietarioId,
);

TurnoDeCaja turnoDePrueba(
  int id, {
  Dinero fondo = const Dinero.centavos(50000),
  String? cerradoEn,
  Dinero? contado,
  Dinero? esperado,
  Dinero? diferencia,
}) => TurnoDeCaja(
  id: id,
  abiertoEn: '2026-12-07T09:00:00Z',
  fondo: fondo,
  cerradoEn: cerradoEn,
  contado: contado,
  esperado: esperado,
  diferencia: diferencia,
);

/// Repositorio de caja en memoria: registra lo que la pantalla le pide y
/// devuelve fichas armadas. Solo implementa lo que las pruebas usan.
class RepositorioDeCajaFalso implements RepositorioDeCaja {
  List<Concepto> catalogo = [concepto(1, 'Consulta'), concepto(2, 'Vacuna')];
  TurnoDeCaja? turnoActual;
  Dinero esperadoAlCerrar = const Dinero.centavos(125000);
  final Map<int, Ticket> fichas = {1: ticketDePrueba(1)};
  Object? errorAlListarTickets;
  List<CargoPendiente> cargos = [];
  Object? errorAlListarCargos;
  final List<FiltrosDeCargosPendientes> filtrosDeCargosPedidos = [];

  final List<ConceptoRequest> conceptosCreados = [];
  final List<(int, ConceptoRequest)> conceptosEditados = [];
  final List<Dinero> turnosAbiertos = [];
  final List<Dinero> turnosCerrados = [];
  final List<TicketRequest> ticketsAbiertos = [];
  final List<(int, TicketRequest)> ticketsEditados = [];
  final List<int> ticketsDescartados = [];
  final List<(int, Dinero)> cobros = [];
  Object? errorAlCobrar;
  final List<(int, String)> cancelaciones = [];
  final List<int> comprobantes = [];
  final List<FiltrosDeTickets> filtrosPedidos = [];
  Object? errorAlCancelar;

  @override
  dynamic noSuchMethod(Invocation invocacion) =>
      throw UnimplementedError('$invocacion');

  @override
  Future<List<Concepto>> conceptos({bool incluirInactivos = false}) async => [
    for (final c in catalogo)
      if (incluirInactivos || c.activo) c,
  ];

  @override
  Future<Concepto> crearConcepto(ConceptoRequest concepto) async {
    conceptosCreados.add(concepto);
    final nuevo = Concepto(
      id: catalogo.length + 1,
      nombre: concepto.nombre,
      tipo: concepto.tipo,
      precio: concepto.precio,
      activo: concepto.activo,
    );
    catalogo = [...catalogo, nuevo];
    return nuevo;
  }

  @override
  Future<Concepto> editarConcepto(int id, ConceptoRequest concepto) async {
    conceptosEditados.add((id, concepto));
    return catalogo.firstWhere((c) => c.id == id);
  }

  @override
  Future<TurnoDeCaja?> turnoAbierto() async => turnoActual;

  @override
  Future<TurnoDeCaja> turno(int id) async => turnoActual!;

  @override
  Future<TurnoDeCaja> abrirTurno(Dinero fondo) async {
    turnosAbiertos.add(fondo);
    turnoActual = turnoDePrueba(1, fondo: fondo);
    return turnoActual!;
  }

  @override
  Future<TurnoDeCaja> cerrarTurno(Dinero contado) async {
    turnosCerrados.add(contado);
    final cerrado = turnoDePrueba(
      1,
      cerradoEn: '2026-12-07T18:00:00Z',
      contado: contado,
      esperado: esperadoAlCerrar,
      diferencia: contado - esperadoAlCerrar,
    );
    turnoActual = null;
    return cerrado;
  }

  Dinero _total(TicketRequest peticion) => peticion.lineas.fold(
    const Dinero.centavos(0),
    (suma, linea) =>
        suma +
        catalogo
            .firstWhere((c) => c.id == linea.conceptoId)
            .precio
            .por(linea.cantidad),
  );

  @override
  Future<ListadoDeTickets> tickets(FiltrosDeTickets filtros) async {
    filtrosPedidos.add(filtros);
    if (errorAlListarTickets != null) throw errorAlListarTickets!;
    final lista = fichas.values.map(resumen).toList();
    return ListadoDeTickets(
      tickets: lista,
      total: lista
          .where((t) => t.estado == 'PAGADO')
          .fold(const Dinero.centavos(0), (suma, t) => suma + t.total),
    );
  }

  @override
  Future<List<CargoPendiente>> cargosPendientes(
    FiltrosDeCargosPendientes filtros,
  ) async {
    filtrosDeCargosPedidos.add(filtros);
    if (errorAlListarCargos != null) throw errorAlListarCargos!;
    return [
      for (final cargo in cargos)
        if ((filtros.propietarioId == null ||
                cargo.propietarioId == filtros.propietarioId) &&
            (filtros.mascotaId == null || cargo.mascotaId == filtros.mascotaId))
          cargo,
    ];
  }

  @override
  Future<Ticket> ticket(int id) async => fichas[id]!;

  @override
  Future<Ticket> abrirTicket(TicketRequest peticion) async {
    ticketsAbiertos.add(peticion);
    final nueva = ticketDePrueba(
      fichas.length + 1,
      total: _total(peticion),
      propietarioId: peticion.propietarioId,
    );
    fichas[nueva.id] = nueva;
    return nueva;
  }

  @override
  Future<Ticket> editarTicket(int id, TicketRequest peticion) async {
    ticketsEditados.add((id, peticion));
    final editada = ticketDePrueba(
      id,
      total: _total(peticion),
      propietarioId: peticion.propietarioId,
    );
    fichas[id] = editada;
    return editada;
  }

  @override
  Future<void> descartarTicket(int id) async {
    ticketsDescartados.add(id);
    fichas.remove(id);
  }

  @override
  Future<Ticket> cobrarTicket(int id, Dinero recibido) async {
    if (errorAlCobrar != null) throw errorAlCobrar!;
    cobros.add((id, recibido));
    final anterior = fichas[id]!;
    final pagada = ticketDePrueba(
      id,
      folio: 7,
      estado: 'PAGADO',
      total: anterior.total,
      recibido: recibido,
      cambio: recibido - anterior.total,
    );
    fichas[id] = pagada;
    cargos.removeWhere((cargo) => cargo.id == id);
    return pagada;
  }

  @override
  Future<Ticket> cancelarTicket(int id, String motivo) async {
    if (errorAlCancelar != null) throw errorAlCancelar!;
    cancelaciones.add((id, motivo));
    final anterior = fichas[id]!;
    final cancelada = ticketDePrueba(
      id,
      folio: anterior.folio,
      estado: 'CANCELADO',
      total: anterior.total,
      recibido: anterior.recibido,
      cambio: anterior.cambio,
    );
    fichas[id] = cancelada;
    return cancelada;
  }

  @override
  Future<List<int>> comprobante(int id) async {
    comprobantes.add(id);
    return const [37, 80, 68, 70];
  }
}

/// Arranca la consola con sesión y abre la Caja. [roles] son los de la clínica.
Future<void> abrirCaja(
  WidgetTester tester, {
  required Entorno entorno,
  required RepositorioDeCajaFalso caja,
  Set<String> roles = const {'clinica_admin'},
  List<String> funciones = const ['ventas'],
  List<String> funcionesDelPlan = const ['ventas'],
}) async {
  // La consola es de escritorio: la superficie por defecto (800×600) deja el
  // contenido en una franja incómoda.
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  entorno.auth.alProcesar = SesionFalsa(rolesDePrueba: const {});
  entorno.sesiones.lista = [clinica(1, roles: roles.toList())];
  entorno.sesiones.alAbrir[1] = sesionDe(
    1,
    roles: roles.toList(),
    funciones: funciones,
  );
  entorno.plan.respuesta = planDeClinica(funciones: funcionesDelPlan);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...entorno.overrides,
        repositorioDeCajaProvider.overrideWithValue(caja),
      ],
      child: const VetcatAdmin(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('Caja'),
    ),
  );
  await tester.pumpAndSettle();
}

/// Abre una pestaña de la Caja por su texto.
Future<void> abrirPestana(WidgetTester tester, String nombre) async {
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text(nombre)),
  );
  await tester.pumpAndSettle();
}
