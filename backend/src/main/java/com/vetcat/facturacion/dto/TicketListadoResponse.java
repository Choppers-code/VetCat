package com.vetcat.facturacion.dto;

import java.math.BigDecimal;
import java.util.List;

/** Tickets filtrados y total del periodo, sin contar cancelados (FAC-008). */
public record TicketListadoResponse(List<TicketResumenResponse> tickets, BigDecimal total) {}
