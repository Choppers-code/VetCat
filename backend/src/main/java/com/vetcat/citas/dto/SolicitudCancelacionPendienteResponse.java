package com.vetcat.citas.dto;

import java.time.OffsetDateTime;

/**
 * Solicitud de cancelación que espera al veterinario (AGE-009), con la cita a la que se refiere.
 * Las horas van en la zona de la clínica.
 */
public record SolicitudCancelacionPendienteResponse(
    Long id, String motivo, OffsetDateTime solicitadaEn, CitaAgendaResponse cita) {}
