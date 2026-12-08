package com.vetcat.facturacion.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.List;

/** Ticket en borrador: sus líneas por concepto y cantidad (FAC-002 y FAC-003). */
public record TicketRequest(
    @NotEmpty(message = "El ticket necesita al menos una línea")
        List<@Valid LineaTicketRequest> lineas,
    Long propietarioId,
    Long consultaId,
    Long mascotaId) {

  public record LineaTicketRequest(
      @NotNull(message = "El concepto es obligatorio") Long conceptoId,
      @Min(value = 1, message = "La cantidad debe ser al menos 1") int cantidad) {}
}
