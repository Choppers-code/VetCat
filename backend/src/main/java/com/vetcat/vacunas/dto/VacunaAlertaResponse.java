package com.vetcat.vacunas.dto;

import java.time.LocalDate;

/** Dosis vigente de una mascota y vacuna, vencida o dentro del umbral (VAC-007). */
public record VacunaAlertaResponse(
    long mascotaId,
    long propietarioId,
    String mascotaNombre,
    String propietarioNombre,
    long vacunaId,
    String vacunaNombre,
    LocalDate proximaDosis,
    int diasRestantes,
    Estado estado) {

  /** VENCIDA si la fecha ya pasó; PROXIMA si es hoy o está dentro del umbral. */
  public enum Estado {
    VENCIDA,
    PROXIMA
  }
}
