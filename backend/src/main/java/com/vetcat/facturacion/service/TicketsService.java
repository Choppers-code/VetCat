package com.vetcat.facturacion.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.facturacion.dto.EmitirTicketRequest;
import com.vetcat.facturacion.dto.TicketRequest;
import com.vetcat.facturacion.dto.TicketResponse;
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
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.tenancy.TenantContext;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.springframework.stereotype.Service;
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
  private final Clock reloj;

  public TicketsService(
      TicketRepository tickets,
      LineaTicketRepository lineas,
      PagoRepository pagos,
      ConceptoRepository conceptos,
      CatalogoFachada catalogo,
      TurnoCajaRepository turnos,
      VerificadorDePlan planes,
      Clock reloj) {
    this.tickets = tickets;
    this.lineas = lineas;
    this.pagos = pagos;
    this.conceptos = conceptos;
    this.catalogo = catalogo;
    this.turnos = turnos;
    this.planes = planes;
    this.reloj = reloj;
  }

  /** Abre un ticket en borrador con sus líneas, copiando nombre y precio del concepto. */
  @Transactional("tenantTransactionManager")
  public TicketResponse crear(TicketRequest datos) {
    Ticket ticket = new Ticket(BigDecimal.ZERO);
    tickets.saveAndFlush(ticket);

    List<LineaTicket> nuevas = new ArrayList<>();
    BigDecimal total = BigDecimal.ZERO;
    for (TicketRequest.LineaTicketRequest pedida : datos.lineas()) {
      Concepto concepto =
          conceptos
              .findById(pedida.conceptoId())
              .filter(Concepto::isActivo)
              .orElseThrow(
                  () -> new TicketInvalidoException("El concepto no existe o está inactivo"));
      LineaTicket linea =
          new LineaTicket(
              ticket.getId(),
              concepto.getId(),
              concepto.getNombre(),
              pedida.cantidad(),
              concepto.getPrecio());
      total = total.add(linea.getSubtotal());
      nuevas.add(linea);
    }
    lineas.saveAllAndFlush(nuevas);
    ticket.recalcularTotal(total);
    return aRespuesta(ticket, nuevas, null);
  }

  /** Cobra el ticket en efectivo: le da folio, lo marca pagado y guarda el cambio. */
  @Transactional("tenantTransactionManager")
  public TicketResponse emitir(long id, EmitirTicketRequest datos) {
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
    ticket.pagar();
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

  /** Comprobante de un ticket cobrado, generado al momento (FAC-008). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public byte[] comprobante(long id) {
    Ticket ticket = tickets.findById(id).orElseThrow(TicketNoEncontradoException::new);
    if (!"PAGADO".equals(ticket.getEstado())) {
      throw new TicketInvalidoException("El comprobante se descarga de un ticket cobrado");
    }
    List<LineaTicket> suyas = lineas.findByTicketIdOrderById(id);
    Pago pago =
        pagos
            .findByTicketId(id)
            .orElseThrow(() -> new TicketInvalidoException("El ticket no tiene pago"));
    Membrete clinica = catalogo.membrete(TenantContext.actual().orElseThrow());
    LocalDate fecha = ticket.getEmitidoEn().atZone(clinica.zona()).toLocalDate();
    return ComprobantePdf.generar(
        clinica,
        ticket.getFolio(),
        fecha,
        suyas,
        ticket.getTotal(),
        pago.getRecibido(),
        pago.getCambio());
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
        cambio);
  }
}
