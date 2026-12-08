package com.vetcat.citas.dto;

import java.time.OffsetDateTime;

/**
 * Cita cancelada por un bloqueo, con los nombres que muestra la consola (CON-009).
 *
 * <p>{@code sinNotificar} es true cuando el propietario de la mascota no tiene cuenta del portal
 * vinculada: no se le pudo crear el aviso de NOT-001 y la clínica debe llamarlo.
 */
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
    String estado,
    boolean sinNotificar) {}
