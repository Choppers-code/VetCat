package com.vetcat.planes.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;

/** Pago manual que registra el super_admin para extender la vigencia (PLA-006). */
public record PagoPlanRequest(
    @NotNull(message = "El monto es obligatorio")
        @DecimalMin(value = "0.00", message = "El monto no puede ser negativo")
        BigDecimal monto,
    @NotNull(message = "El inicio del periodo es obligatorio") LocalDate periodoDesde,
    @NotNull(message = "El fin del periodo es obligatorio") LocalDate periodoHasta) {}
