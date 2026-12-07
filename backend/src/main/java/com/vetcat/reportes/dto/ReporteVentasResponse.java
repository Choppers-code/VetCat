package com.vetcat.reportes.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

/** Ventas pagadas por día en un rango, sin cancelados (REP-002). */
public record ReporteVentasResponse(
    LocalDate desde,
    LocalDate hasta,
    long tickets,
    BigDecimal total,
    List<VentaDiaResponse> porDia) {

  /** Tickets pagados y total de un día. */
  public record VentaDiaResponse(LocalDate dia, long tickets, BigDecimal total) {}
}
