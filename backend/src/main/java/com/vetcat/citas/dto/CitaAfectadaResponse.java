package com.vetcat.citas.dto;

import java.time.OffsetDateTime;

/**
 * Cita futura que se vería afectada por desactivar un consultorio o un veterinario, o por cambiar
 * un horario (CON-005 a CON-009). Inicio y fin en la zona de la clínica.
 */
public record CitaAfectadaResponse(
    Long id,
    Long mascotaId,
    Long veterinarioId,
    Long consultorioId,
    OffsetDateTime inicio,
    OffsetDateTime fin,
    String estado) {}
