package com.vetcat.citas.dto;

import java.time.OffsetDateTime;

/** Cita cancelada por un bloqueo, con los nombres que muestra la consola (CON-009). */
public record CitaDeBloqueoResponse(
    Long id,
    Long mascotaId,
    String mascotaNombre,
    Long propietarioId,
    String propietarioNombre,
    Long consultorioId,
    String consultorioNombre,
    OffsetDateTime inicio,
    OffsetDateTime fin,
    String estado) {}
