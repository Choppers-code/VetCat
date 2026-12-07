package com.vetcat.portal.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.OffsetDateTime;

/** Lo que el cliente ve de una cita (AGE-014): sin consultorio, dirección ni veterinario. */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record CitaPortalResponse(
    Long id,
    Long mascotaId,
    String mascotaNombre,
    OffsetDateTime inicio,
    OffsetDateTime fin,
    String estado,
    String tipo,
    String motivo,
    boolean cancelacionSolicitada,
    String motivoRechazoCancelacion) {}
