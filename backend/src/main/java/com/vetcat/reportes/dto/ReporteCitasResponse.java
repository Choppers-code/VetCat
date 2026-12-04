package com.vetcat.reportes.dto;

import java.time.LocalDate;
import java.util.List;

/** Reporte de citas por estado y por veterinario en un rango (REP-001). */
public record ReporteCitasResponse(
    LocalDate desde,
    LocalDate hasta,
    long total,
    List<ConteoPorEstadoResponse> porEstado,
    List<ConteoPorVeterinarioResponse> porVeterinario) {

  /** Citas de un estado y su porcentaje del total. */
  public record ConteoPorEstadoResponse(String estado, long citas, double porcentaje) {}

  /** Citas de un veterinario. */
  public record ConteoPorVeterinarioResponse(long veterinarioId, long citas) {}
}
