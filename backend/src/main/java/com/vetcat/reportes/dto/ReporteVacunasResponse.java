package com.vetcat.reportes.dto;

import java.time.LocalDate;
import java.util.List;

/** Dosis aplicadas de cada vacuna en un rango (REP-003). */
public record ReporteVacunasResponse(
    LocalDate desde, LocalDate hasta, List<DosisPorVacunaResponse> porVacuna) {

  /** Dosis de una vacuna; sin mascota, propietario, lote ni veterinario (REP-003). */
  public record DosisPorVacunaResponse(long vacunaId, String nombre, long dosis) {}
}
