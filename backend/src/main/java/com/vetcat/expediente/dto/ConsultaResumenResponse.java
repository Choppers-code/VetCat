package com.vetcat.expediente.dto;

import java.time.Instant;
import java.util.UUID;

/** Fila del historial de una mascota (EXP-007). */
public record ConsultaResumenResponse(
    Long id,
    Long citaId,
    Instant abiertaEn,
    UUID veterinarioKeycloakId,
    String motivo,
    String diagnostico) {}
