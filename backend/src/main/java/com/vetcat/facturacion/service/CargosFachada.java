package com.vetcat.facturacion.service;

import com.vetcat.facturacion.dto.TicketRequest;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Cargos que otros módulos dejan pendientes de cobro. No exige rol de recepción: lo llama el
 * sistema desde la acción del veterinario (VAC-006) y recepción lo cobra después.
 */
@Service
public class CargosFachada {

  private final TicketsService tickets;

  public CargosFachada(TicketsService tickets) {
    this.tickets = tickets;
  }

  /**
   * Deja un ticket en borrador con una línea del concepto, ligado a la mascota y a su propietario.
   * No emite, no cobra y no descuenta stock: eso ocurre cuando recepción lo emite (FAC-003 e
   * INV-003). Corre en la transacción de quien llama, para que un fallo no deje la aplicación sin
   * su cargo.
   *
   * @return id del borrador creado
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public long crearPendienteDeVacuna(long conceptoId, long mascotaId, long propietarioId) {
    return tickets
        .crear(
            new TicketRequest(
                List.of(new TicketRequest.LineaTicketRequest(conceptoId, 1)),
                propietarioId,
                null,
                mascotaId))
        .id();
  }
}
