package com.vetcat.facturacion.service;

import com.vetcat.facturacion.dto.EmitirTicketRequest;
import com.vetcat.facturacion.dto.TicketRequest;
import com.vetcat.facturacion.dto.TicketResponse;
import com.vetcat.facturacion.entity.Concepto;
import com.vetcat.facturacion.entity.LineaTicket;
import com.vetcat.facturacion.entity.Pago;
import com.vetcat.facturacion.entity.Ticket;
import com.vetcat.facturacion.repository.ConceptoRepository;
import com.vetcat.facturacion.repository.LineaTicketRepository;
import com.vetcat.facturacion.repository.PagoRepository;
import com.vetcat.facturacion.repository.TicketRepository;
import java.math.BigDecimal;
import java.time.Clock;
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
  private final Clock reloj;

  public TicketsService(
      TicketRepository tickets,
      LineaTicketRepository lineas,
      PagoRepository pagos,
      ConceptoRepository conceptos,
      Clock reloj) {
    this.tickets = tickets;
    this.lineas = lineas;
    this.pagos = pagos;
    this.conceptos = conceptos;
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

    tickets.bloquearFolio(CLAVE_FOLIO);
    long folio = Optional.ofNullable(tickets.ultimoFolio()).orElse(0L) + 1;
    ticket.emitir(folio, reloj.instant());
    BigDecimal cambio = datos.recibido().subtract(total);
    pagos.saveAndFlush(new Pago(id, datos.recibido(), cambio));
    return aRespuesta(ticket, suyas, cambio);
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public TicketResponse consultar(long id) {
    Ticket ticket = tickets.findById(id).orElseThrow(TicketNoEncontradoException::new);
    List<LineaTicket> suyas = lineas.findByTicketIdOrderById(id);
    BigDecimal cambio = pagos.findByTicketId(id).map(Pago::getCambio).orElse(null);
    return aRespuesta(ticket, suyas, cambio);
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
