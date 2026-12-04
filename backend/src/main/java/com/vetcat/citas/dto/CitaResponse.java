package com.vetcat.citas.dto;

import java.time.OffsetDateTime;

public record CitaResponse(
    Long id,
    Long mascotaId,
    Long veterinarioId,
    String tipo,
    Long consultorioId,
    String direccion,
    OffsetDateTime inicio,
    OffsetDateTime fin,
    String estado,
    String motivo,
    Long reprogramadaDe) {}
