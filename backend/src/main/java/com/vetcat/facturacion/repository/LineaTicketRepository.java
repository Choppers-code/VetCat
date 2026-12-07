package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.LineaTicket;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

/** Líneas de un ticket (FAC-003). */
public interface LineaTicketRepository extends JpaRepository<LineaTicket, Long> {

  List<LineaTicket> findByTicketIdOrderById(Long ticketId);

  void deleteByTicketId(Long ticketId);
}
