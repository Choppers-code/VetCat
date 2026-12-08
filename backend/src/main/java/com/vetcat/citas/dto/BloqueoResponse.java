package com.vetcat.citas.dto;

import java.time.Instant;
import java.util.List;

public record BloqueoResponse(
    Long id,
    Long veterinarioId,
    Long consultorioId,
    Instant inicio,
    Instant fin,
    String motivo,
    boolean activo,
    Long autorId,
    String autorNombre,
    Integer citasCanceladas,
    List<CitaDeBloqueoResponse> citas) {}
