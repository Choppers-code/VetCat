package com.vetcat.citas.dto;

import java.time.Instant;

public record BloqueoResponse(
    Long id,
    Long veterinarioId,
    Long consultorioId,
    Instant inicio,
    Instant fin,
    String motivo,
    boolean activo,
    Integer citasCanceladas) {}
