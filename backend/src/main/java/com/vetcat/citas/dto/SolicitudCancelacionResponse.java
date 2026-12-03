package com.vetcat.citas.dto;

import java.time.Instant;

public record SolicitudCancelacionResponse(
    Long id, Long citaId, String estado, String motivo, Instant resueltaEn) {}
