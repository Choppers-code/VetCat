package com.vetcat.facturacion.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.expediente.service.ExpedienteDelClienteFachada;
import com.vetcat.facturacion.dto.CargoPendienteResponse;
import com.vetcat.facturacion.dto.EmitirTicketRequest;
import com.vetcat.facturacion.dto.TicketListadoResponse;
import com.vetcat.facturacion.dto.TicketRequest;
import com.vetcat.facturacion.dto.TicketResponse;
import com.vetcat.facturacion.dto.TicketResumenResponse;
import com.vetcat.facturacion.entity.Concepto;
import com.vetcat.facturacion.entity.LineaTicket;
import com.vetcat.facturacion.entity.Pago;
import com.vetcat.facturacion.entity.Ticket;
import com.vetcat.facturacion.entity.TurnoCaja;
import com.vetcat.facturacion.repository.ConceptoRepository;
import com.vetcat.facturacion.repository.LineaTicketRepository;
import com.vetcat.facturacion.repository.PagoRepository;
import com.vetcat.facturacion.repository.TicketRepository;
import com.vetcat.facturacion.repository.TurnoCajaRepository;
import com.vetcat.inventario.service.InventarioFachada;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantContext;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Tickets de venta interna en efectivo (FAC-002 a FAC-004).
 *
 * <p>El folio es secuencial por clínica y sin huecos: se calcula dentro de la transacción, con la
 * fila del ticket bloqueada y un candado de asesoría que serializa el cálculo entre cobros.
 */
@Service
public class TicketsService {

  /** Clave del candado de asesoría; serializa el folio dentro de la base. */
  private static final long CLAVE_FOLIO = 4_810_516L;

  private final TicketRepository tickets;
  private final LineaTicketRepository lineas;
  private final PagoRepository pagos;
  private final ConceptoRepository conceptos;
  private final CatalogoFachada catalogo;
  private final TurnoCajaRepository turnos;
  private final VerificadorDePlan planes;
  private final InventarioFachada inventario;
  private final PropietarioFachada propietarios;
  private final MascotaFachada mascotas;
  private final ExpedienteDelClienteFachada expediente;
  private final Clock reloj;

  public TicketsService(
      TicketRepository tickets,
      LineaTicketRepository lineas,
      PagoRepository pagos,
      ConceptoRepository conceptos,
      CatalogoFachada catalogo,
      TurnoCajaRepository turnos,
      VerificadorDePlan planes,
      InventarioFachada inventario,
      PropietarioFachada propietarios,
      MascotaFachada mascotas,
      ExpedienteDelClienteFachada expediente,
      Clock reloj) {
    this.tickets = tickets;
    this.lineas = lineas;
    this.pagos = pagos;
    this.conceptos = conceptos;
    this.catalogo = catalogo;
    this.turnos = turnos;
    this.planes = planes;
    this.inventario = inventario;
    this.propietarios = propietarios;
    this.mascotas = mascotas;
    this.expediente = expediente;
    this.reloj = reloj;
  }

  /** Abre un ticket en borrador con sus líneas, copiando nombre y precio del concepto. */
  @Transactional("tenantTransactionManager")
  public TicketResponse crear(TicketRequest datos) {
    return crear(datos, "RECEPCION");
  }

  /**
   * Cargo que deja el veterinario al aplicar una vacuna (VAC-006): un borrador de una línea con
   * origen VACUNA, ligado a mascota y propietario. No emite, no cobra ni descuenta stock. Corre en
   * la transacción de la aplicación para que un fallo no deje la dosis sin su cargo.
   *
   * @return id del borrador creado
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public long crearPendienteDeVacuna(long conceptoId, long mascotaId, long propietarioId) {
    return crear(
            new TicketRequest(
                List.of(new TicketRequest.LineaTicketRequest(conceptoId, 1)),
                propietarioId,
                null,
                mascotaId),
            "VACUNA")
        .id();
  }

  private TicketResponse crear(TicketRequest datos, String origen) {
    Ticket ticket = new Ticket(BigDecimal.ZERO, origen);
    enlazar(ticket, datos);
    tickets.saveAndFlush(ticket);
    Lineas nuevas = armarLineas(ticket.getId(), datos.lineas());
    lineas.saveAllAndFlush(nuevas.filas());
    ticket.recalcularTotal(nuevas.total());
    return aRespuesta(ticket, nuevas.filas(), null);
  }

  /** Edita un borrador: reemplaza líneas y enlaces; un ticket emitido no se toca (FAC-002). */
  @Transactional("tenantTransactionManager")
  public TicketResponse editar(long id, TicketRequest datos) {
    Ticket ticket = tickets.findForUpdateById(id).orElseThrow(TicketNoEncontradoException::new);
    if (!"BORRADOR".equals(ticket.getEstado())) {
      throw new TicketInvalidoException("Solo se edita un ticket en borrador");
    }
    enlazar(ticket, datos);
    lineas.deleteByTicketId(id);
    Lineas nuevas = armarLineas(id, datos.lineas());
    lineas.saveAllAndFlush(nuevas.filas());
    ticket.recalcularTotal(nuevas.total());
    return aRespuesta(ticket, nuevas.filas(), null);
  }

  /** Descarta un borrador y sus líneas; los emitidos no se borran (FAC-002). */
  @Transactional("tenantTransactionManager")
  public void descartar(long id) {
    Ticket ticket = tickets.findForUpdateById(id).orElseThrow(TicketNoEncontradoException::new);
    if (!"BORRADOR".equals(ticket.getEstado())) {
      throw new TicketInvalidoException("Solo se descarta un ticket en borrador");
    }
    lineas.deleteByTicketId(id);
    tickets.delete(ticket);
  }

  /**
   * Enlaces opcionales: un ticket de mostrador no tiene ninguno. Si liga una consulta cerrada, la
   * mascota y el propietario salen de ella; si además los mandan, tienen que coincidir. Sin
   * consulta, la mascota es opcional y de ella sale el propietario (FAC-002 y VAC-006).
   */
  private void enlazar(Ticket ticket, TicketRequest datos) {
    Long propietarioId = datos.propietarioId();
    Long consultaId = datos.consultaId();
    Long mascotaId = datos.mascotaId();
    if (consultaId != null) {
      long mascotaDeConsulta =
          expediente
              .mascotaDeConsultaCerrada(consultaId)
              .orElseThrow(
                  () -> new TicketInvalidoException("La consulta no existe o no está cerrada"));
      if (mascotaId != null && mascotaId.longValue() != mascotaDeConsulta) {
        throw new TicketInvalidoException("La mascota no pertenece a la consulta");
      }
      mascotaId = mascotaDeConsulta;
      long duenio = mascotas.propietarioDe(mascotaId);
      if (propietarioId != null && propietarioId.longValue() != duenio) {
        throw new TicketInvalidoException("La consulta no pertenece al propietario");
      }
      propietarioId = duenio;
    } else if (mascotaId != null) {
      long duenio = mascotas.propietarioDe(mascotaId);
      if (propietarioId != null && propietarioId.longValue() != duenio) {
        throw new TicketInvalidoException("La mascota no pertenece al propietario");
      }
      propietarioId = duenio;
    }
    if (propietarioId != null) {
      propietarios.retenerActivo(propietarioId);
    }
    ticket.enlazar(propietarioId, consultaId, mascotaId);
  }

  private record Lineas(List<LineaTicket> filas, BigDecimal total) {}

  private Lineas armarLineas(long ticketId, List<TicketRequest.LineaTicketRequest> pedidas) {
    List<LineaTicket> filas = new ArrayList<>();
    BigDecimal total = BigDecimal.ZERO;
    for (TicketRequest.LineaTicketRequest pedida : pedidas) {
      Concepto concepto =
          conceptos
              .findById(pedida.conceptoId())
              .filter(Concepto::isActivo)
              .orElseThrow(
                  () -> new TicketInvalidoException("El concepto no existe o está inactivo"));
      LineaTicket linea =
          new LineaTicket(
              ticketId,
              concepto.getId(),
              concepto.getNombre(),
              pedida.cantidad(),
              concepto.getPrecio());
      total = total.add(linea.getSubtotal());
      filas.add(linea);
    }
    return new Lineas(filas, total);
  }

  /** Cobra el ticket en efectivo: le da folio, lo marca pagado y guarda el cambio. */
  @Transactional("tenantTransactionManager")
  public TicketResponse emitir(long id, EmitirTicketRequest datos, java.util.UUID actor) {
    Ticket ticket = tickets.findForUpdateById(id).orElseThrow(TicketNoEncontradoException::new);
    if (!"BORRADOR".equals(ticket.getEstado())) {
      throw new TicketInvalidoException("El ticket ya está cobrado");
    }
    List<LineaTicket> suyas = lineas.findByTicketIdOrderById(id);
    if (suyas.isEmpty()) {
      throw new TicketInvalidoException("El ticket no tiene líneas");
    }
    BigDecimal total = ticket.getTotal();
    if (datos.recibido().compareTo(total) < 0) {
      throw new TicketInvalidoException("El efectivo no cubre el total");
    }

    Long turnoId = resolverTurno();
    tickets.bloquearFolio(CLAVE_FOLIO);
    long folio = Optional.ofNullable(tickets.ultimoFolio()).orElse(0L) + 1;
    ticket.emitir(folio, reloj.instant());
    // FAC-003 y FAC-004 se componen en la misma transacción: la venta es en efectivo, sin apartado.
    // Se marca pagado antes del descuento porque una consulta nativa fuerza el vaciado de la
    // sesión y el ticket no puede persistirse en su estado intermedio EMITIDO.
    ticket.pagar();
    // El descuento de stock ocurre en la misma transacción que el cobro (INV-003 e INV-004).
    inventario.descontar(
        TenantContext.actual().orElseThrow(),
        "ticket:" + id,
        suyas.stream()
            .map(linea -> new InventarioFachada.Linea(linea.getConceptoId(), linea.getCantidad()))
            .toList(),
        actor);
    BigDecimal cambio = datos.recibido().subtract(total);
    pagos.saveAndFlush(new Pago(id, datos.recibido(), cambio, turnoId));
    return aRespuesta(ticket, suyas, cambio);
  }

  /** Cancela un ticket cobrado, con motivo y autor; no se borra (FAC-006). */
  @Transactional("tenantTransactionManager")
  public TicketResponse cancelar(long id, String motivo, java.util.UUID actor) {
    Ticket ticket = tickets.findForUpdateById(id).orElseThrow(TicketNoEncontradoException::new);
    if (!"PAGADO".equals(ticket.getEstado())) {
      throw new TicketInvalidoException("Solo se cancela un ticket cobrado");
    }
    verificarTurnoAbierto(id);
    inventario.devolver(TenantContext.actual().orElseThrow(), "ticket:" + id, actor);
    ticket.cancelar(actor, motivo.strip(), reloj.instant());
    BigDecimal cambio = pagos.findByTicketId(id).map(Pago::getCambio).orElse(null);
    return aRespuesta(ticket, lineas.findByTicketIdOrderById(id), cambio);
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public TicketResponse consultar(long id) {
    Ticket ticket = tickets.findById(id).orElseThrow(TicketNoEncontradoException::new);
    List<LineaTicket> suyas = lineas.findByTicketIdOrderById(id);
    BigDecimal cambio = pagos.findByTicketId(id).map(Pago::getCambio).orElse(null);
    return aRespuesta(ticket, suyas, cambio);
  }

  /** Listado por fecha, folio, estado o propietario y total del periodo (FAC-008). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public TicketListadoResponse listar(
      LocalDate desde, LocalDate hasta, Long folio, String estado, Long propietarioId) {
    if (estado != null && !Set.of("BORRADOR", "PAGADO", "CANCELADO").contains(estado)) {
      throw new TicketInvalidoException("El estado no es válido");
    }
    if (desde != null && hasta != null && desde.isAfter(hasta)) {
      throw new TicketInvalidoException("El rango de fechas no es válido");
    }
    ZoneId zona = catalogo.membrete(TenantContext.actual().orElseThrow()).zona();
    Instant inicio = desde == null ? Instant.EPOCH : desde.atStartOfDay(zona).toInstant();
    Instant fin =
        hasta == null
            ? Instant.parse("9999-12-31T23:59:59Z")
            : hasta.plusDays(1).atStartOfDay(zona).toInstant();
    Long folioBuscado = folio == null ? -1L : folio;
    Long propietarioBuscado = propietarioId == null ? -1L : propietarioId;
    String estadoBuscado = estado == null ? "" : estado;
    List<TicketResumenResponse> filas =
        tickets.buscar(inicio, fin, folioBuscado, estadoBuscado, propietarioBuscado).stream()
            .map(
                ticket ->
                    new TicketResumenResponse(
                        ticket.getId(),
                        ticket.getFolio(),
                        ticket.getEstado(),
                        ticket.getTotal(),
                        ticket.getCreadoEn().atZone(zona).toOffsetDateTime(),
                        ticket.getPropietarioId(),
                        ticket.getConsultaId(),
                        ticket.getMascotaId()))
            .toList();
    return new TicketListadoResponse(
        filas, tickets.total(inicio, fin, folioBuscado, estadoBuscado, propietarioBuscado));
  }

  /**
   * Cargos en borrador pendientes de cobro, con sus conceptos, filtrables por propietario y mascota
   * (FAC-002 y VAC-006). Solo lista lo que aún no se emitió ni se cobró; no cobra, no emite y no
   * descuenta stock.
   */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<CargoPendienteResponse> pendientes(Long propietarioId, Long mascotaId) {
    ZoneId zona = catalogo.membrete(TenantContext.actual().orElseThrow()).zona();
    List<Ticket> borradores =
        tickets.borradoresPendientes(
            propietarioId == null ? -1L : propietarioId, mascotaId == null ? -1L : mascotaId);
    if (borradores.isEmpty()) {
      return List.of();
    }
    Map<Long, List<LineaTicket>> lineasPorTicket =
        lineas
            .findByTicketIdInOrderByTicketIdAscIdAsc(
                borradores.stream().map(Ticket::getId).toList())
            .stream()
            .collect(Collectors.groupingBy(LineaTicket::getTicketId));
    return borradores.stream()
        .map(
            ticket ->
                new CargoPendienteResponse(
                    ticket.getId(),
                    ticket.getEstado(),
                    ticket.getOrigen(),
                    lineasPorTicket.getOrDefault(ticket.getId(), List.of()).stream()
                        .map(
                            linea ->
                                new CargoPendienteResponse.ConceptoPendiente(
                                    linea.getNombre(),
                                    linea.getCantidad(),
                                    linea.getPrecioUnitario(),
                                    linea.getSubtotal()))
                        .toList(),
                    ticket.getTotal(),
                    ticket.getMascotaId(),
                    ticket.getPropietarioId(),
                    ticket.getCreadoEn().atZone(zona).toOffsetDateTime()))
        .toList();
  }

  /** Comprobante de un ticket cobrado o cancelado, generado al momento (FAC-008). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public byte[] comprobante(long id) {
    Ticket ticket = tickets.findById(id).orElseThrow(TicketNoEncontradoException::new);
    boolean cancelado = "CANCELADO".equals(ticket.getEstado());
    if (!"PAGADO".equals(ticket.getEstado()) && !cancelado) {
      throw new TicketInvalidoException("El comprobante se descarga de un ticket cobrado");
    }
    List<LineaTicket> suyas = lineas.findByTicketIdOrderById(id);
    Pago pago = pagos.findByTicketId(id).orElse(null);
    Membrete clinica = catalogo.membrete(TenantContext.actual().orElseThrow());
    LocalDate fecha = ticket.getEmitidoEn().atZone(clinica.zona()).toLocalDate();
    return ComprobantePdf.generar(
        clinica,
        ticket.getFolio(),
        fecha,
        suyas,
        ticket.getTotal(),
        pago == null ? null : pago.getRecibido(),
        pago == null ? null : pago.getCambio(),
        cancelado,
        ticket.getMotivoCancelacion());
  }

  /**
   * Turno al que se imputa el cobro. Si el plan incluye `turno_caja`, es obligatorio y se bloquea
   * para que un cierre simultáneo no deje el pago fuera del arqueo (FAC-009).
   */
  private Long resolverTurno() {
    long clinicaId = TenantContext.actual().orElseThrow();
    boolean exigeTurno =
        planes.planDe(clinicaId).map(plan -> plan.incluye("turno_caja")).orElse(false);
    if (exigeTurno) {
      return turnos
          .bloquearAbierto()
          .orElseThrow(() -> new TicketInvalidoException("No hay un turno de caja abierto"))
          .getId();
    }
    return turnos.findFirstByCerradoEnIsNull().map(TurnoCaja::getId).orElse(null);
  }

  /** FAC-007: un ticket de un turno cerrado no se cancela. */
  private void verificarTurnoAbierto(long ticketId) {
    Optional<Pago> pago = pagos.findByTicketId(ticketId);
    if (pago.isEmpty() || pago.get().getTurnoId() == null) {
      return;
    }
    turnos
        .bloquearPorId(pago.get().getTurnoId())
        .filter(turno -> turno.getCerradoEn() != null)
        .ifPresent(
            turno -> {
              throw new TicketInvalidoException("El turno de caja ya está cerrado");
            });
  }

  private static TicketResponse aRespuesta(
      Ticket ticket, List<LineaTicket> lineas, BigDecimal cambio) {
    List<TicketResponse.LineaResponse> filas =
        lineas.stream()
            .map(
                l ->
                    new TicketResponse.LineaResponse(
                        l.getNombre(), l.getCantidad(), l.getPrecioUnitario(), l.getSubtotal()))
            .toList();
    BigDecimal recibido = cambio == null ? null : ticket.getTotal().add(cambio);
    return new TicketResponse(
        ticket.getId(),
        ticket.getFolio(),
        ticket.getEstado(),
        ticket.getTotal(),
        filas,
        recibido,
        cambio,
        ticket.getPropietarioId(),
        ticket.getConsultaId(),
        ticket.getMascotaId());
  }
}
