import 'package:vetcat_core/vetcat_core.dart';

import 'modelos_de_caja.dart';

/// Llamadas de la caja a la API. La interfaz nunca llama a la API
/// directamente.
class RepositorioDeCaja {
  RepositorioDeCaja(this._api);

  final ApiCliente _api;

  Future<List<Concepto>> conceptos({bool incluirInactivos = false}) =>
      _api.obtener(
        '/conceptos',
        parametros: {'incluirInactivos': incluirInactivos},
        convertir: (datos) => [
          for (final concepto in datos! as List<Object?>)
            Concepto.desdeJson(concepto! as Map<String, Object?>),
        ],
      );

  Future<Concepto> crearConcepto(ConceptoRequest concepto) => _api.enviar(
    '/conceptos',
    cuerpo: concepto.aJson(),
    convertir: (datos) => Concepto.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Concepto> editarConcepto(int id, ConceptoRequest concepto) =>
      _api.actualizar(
        '/conceptos/$id',
        cuerpo: concepto.aJson(),
        convertir: (datos) =>
            Concepto.desdeJson(datos! as Map<String, Object?>),
      );

  Future<TurnoDeCaja?> turnoAbierto() => _api.obtener(
    '/caja/turnos',
    convertir: (datos) => datos == null
        ? null
        : TurnoDeCaja.desdeJson(datos as Map<String, Object?>),
  );

  Future<TurnoDeCaja> turno(int id) => _api.obtener(
    '/caja/turnos/$id',
    convertir: (datos) => TurnoDeCaja.desdeJson(datos! as Map<String, Object?>),
  );

  Future<TurnoDeCaja> abrirTurno(Dinero fondo) => _api.enviar(
    '/caja/turnos',
    cuerpo: {'fondo': fondo.numero},
    convertir: (datos) => TurnoDeCaja.desdeJson(datos! as Map<String, Object?>),
  );

  Future<TurnoDeCaja> cerrarTurno(Dinero contado) => _api.enviar(
    '/caja/turnos/cerrar',
    cuerpo: {'contado': contado.numero},
    convertir: (datos) => TurnoDeCaja.desdeJson(datos! as Map<String, Object?>),
  );

  Future<ListadoDeTickets> tickets(FiltrosDeTickets filtros) => _api.obtener(
    '/tickets',
    parametros: filtros.aParametros(),
    convertir: (datos) =>
        ListadoDeTickets.desdeJson(datos! as Map<String, Object?>),
  );

  /// Cargos en borrador con al menos una línea, listos para cobrar en su
  /// ticket (FAC-002 y VAC-006). La API filtra por propietario y/o mascota.
  Future<List<CargoPendiente>> cargosPendientes(
    FiltrosDeCargosPendientes filtros,
  ) => _api.obtener(
    '/tickets/pendientes',
    parametros: filtros.aParametros(),
    convertir: (datos) => [
      for (final cargo in datos! as List<Object?>)
        CargoPendiente.desdeJson(cargo! as Map<String, Object?>),
    ],
  );

  Future<Ticket> ticket(int id) => _api.obtener(
    '/tickets/$id',
    convertir: (datos) => Ticket.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Ticket> abrirTicket(TicketRequest peticion) => _api.enviar(
    '/tickets',
    cuerpo: peticion.aJson(),
    convertir: (datos) => Ticket.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Ticket> editarTicket(int id, TicketRequest peticion) =>
      _api.actualizar(
        '/tickets/$id',
        cuerpo: peticion.aJson(),
        convertir: (datos) => Ticket.desdeJson(datos! as Map<String, Object?>),
      );

  Future<void> descartarTicket(int id) =>
      _api.solicitar<void>('DELETE', '/tickets/$id', convertir: (_) {});

  /// Cobra en efectivo: el backend asigna el folio y guarda el cambio.
  Future<Ticket> cobrarTicket(int id, Dinero recibido) => _api.enviar(
    '/tickets/$id/emitir',
    cuerpo: {'recibido': recibido.numero},
    convertir: (datos) => Ticket.desdeJson(datos! as Map<String, Object?>),
  );

  Future<Ticket> cancelarTicket(int id, String motivo) => _api.enviar(
    '/tickets/$id/cancelar',
    cuerpo: {'motivo': motivo},
    convertir: (datos) => Ticket.desdeJson(datos! as Map<String, Object?>),
  );

  Future<List<int>> comprobante(int id) =>
      _api.descargar('/tickets/$id/comprobante.pdf');
}
