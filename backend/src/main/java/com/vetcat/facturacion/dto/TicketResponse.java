package com.vetcat.facturacion.dto;

import java.math.BigDecimal;
import java.util.List;

/** Ticket con sus líneas y, si ya se cobró, el efectivo y el cambio. */
public record TicketResponse(
    Long id,
    Long folio,
    String estado,
    BigDecimal total,
    List<LineaResponse> lineas,
    BigDecimal recibido,
    BigDecimal cambio,
    Long propietarioId,
    Long consultaId,
    Long mascotaId) {

  /** Línea vendida, con el nombre y el precio copiados del concepto. */
  public record LineaResponse(
      String nombre, int cantidad, BigDecimal precioUnitario, BigDecimal subtotal) {}
}
