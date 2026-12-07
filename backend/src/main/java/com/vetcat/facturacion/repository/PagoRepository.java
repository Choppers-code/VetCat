package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.Pago;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

/** Pagos de caja (FAC-004). */
public interface PagoRepository extends JpaRepository<Pago, Long> {

  Optional<Pago> findByTicketId(Long ticketId);

  /** Efectivo cobrado en un turno: lo recibido menos el cambio (FAC-010). */
  @org.springframework.data.jpa.repository.Query(
      "select coalesce(sum(p.recibido - p.cambio), 0) from Pago p where p.turnoId = :turnoId")
  java.math.BigDecimal sumaPorTurno(
      @org.springframework.data.repository.query.Param("turnoId") Long turnoId);
}
