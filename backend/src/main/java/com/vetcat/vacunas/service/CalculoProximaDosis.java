package com.vetcat.vacunas.service;

import java.time.LocalDate;
import org.springframework.http.HttpStatus;

/** Próxima dosis (VAC-003 y VAC-004): la calculada y la efectiva, con o sin ajuste manual. */
public record CalculoProximaDosis(LocalDate calculada, LocalDate efectiva, boolean ajustada) {

  public static CalculoProximaDosis de(
      LocalDate fechaAplicacion, int intervaloDias, LocalDate ajuste) {
    LocalDate calculada = fechaAplicacion.plusDays(intervaloDias);
    if (ajuste == null) {
      return new CalculoProximaDosis(calculada, calculada, false);
    }
    if (!ajuste.isAfter(fechaAplicacion)) {
      throw new VacunasException(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "La próxima dosis ajustada debe ser posterior a la fecha de aplicación");
    }
    return new CalculoProximaDosis(calculada, ajuste, true);
  }
}
