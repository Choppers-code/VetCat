package com.vetcat.facturacion.dto;

import java.math.BigDecimal;
import java.time.Instant;

/** Turno de caja y, al cerrarlo, su arqueo. */
public record TurnoResponse(
    Long id,
    Instant abiertoEn,
    BigDecimal fondo,
    Instant cerradoEn,
    BigDecimal contado,
    BigDecimal esperado,
    BigDecimal diferencia) {}
