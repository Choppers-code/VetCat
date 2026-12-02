package com.vetcat.planes.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/** Resultado de registrar un pago: periodo cubierto y vigencia resultante. */
public record PagoPlanResponse(
    Long clinicaId,
    BigDecimal monto,
    LocalDate periodoDesde,
    LocalDate periodoHasta,
    LocalDate vigenteHasta,
    boolean reactivada) {}
