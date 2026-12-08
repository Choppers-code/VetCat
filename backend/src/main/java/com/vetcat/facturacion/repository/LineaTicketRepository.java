package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.LineaTicket;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

/** Líneas de un ticket (FAC-003). */
public interface LineaTicketRepository extends JpaRepository<LineaTicket, Long> {

  List<LineaTicket> findByTicketIdOrderById(Long ticketId);

  /** Líneas de varios tickets en una sola consulta, para la bandeja de pendientes. */
  List<LineaTicket> findByTicketIdInOrderByTicketIdAscIdAsc(Collection<Long> ticketIds);

  void deleteByTicketId(Long ticketId);
}
