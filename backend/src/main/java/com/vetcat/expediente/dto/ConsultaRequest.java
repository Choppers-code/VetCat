package com.vetcat.expediente.dto;

/**
 * Abre una consulta: con {@code citaId} la cita manda la mascota; sin ella se indica la mascota.
 */
public record ConsultaRequest(Long citaId, Long mascotaId) {}
