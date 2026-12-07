package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.Pago;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

/** Pagos de caja (FAC-004). */
public interface PagoRepository extends JpaRepository<Pago, Long> {

  Optional<Pago> findByTicketId(Long ticketId);
}
