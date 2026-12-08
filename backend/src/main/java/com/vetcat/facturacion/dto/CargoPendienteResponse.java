package com.vetcat.facturacion.dto;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;

/**
 * Cargo en borrador pendiente de cobro (FAC-002 y VAC-006). Solo lleva lo anotado para cobrar, la
 * mascota, el propietario y el origen; ningún dato clínico.
 */
public record CargoPendienteResponse(
    Long id,
    String estado,
    String origen,
    List<ConceptoPendiente> conceptos,
    BigDecimal importe,
    Long mascotaId,
    Long propietarioId,
    OffsetDateTime creadoEn) {

  /** Línea anotada: nombre y precio que se copiaron del concepto al abrir el borrador. */
  public record ConceptoPendiente(
      String nombre, int cantidad, BigDecimal precioUnitario, BigDecimal subtotal) {}
}
