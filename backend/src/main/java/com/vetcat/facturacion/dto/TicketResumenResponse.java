package com.vetcat.facturacion.dto;

import java.math.BigDecimal;
import java.time.OffsetDateTime;

/** Fila del listado de tickets (FAC-008). */
public record TicketResumenResponse(
    Long id,
    Long folio,
    String estado,
    BigDecimal total,
    OffsetDateTime creadoEn,
    Long propietarioId,
    Long consultaId,
    Long mascotaId) {}
