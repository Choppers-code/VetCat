package com.vetcat.facturacion.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

/** Efectivo contado al cerrar el turno (FAC-010). */
public record CerrarTurnoRequest(
    @NotNull(message = "Lo contado es obligatorio")
        @DecimalMin(value = "0.00", message = "Lo contado no puede ser negativo")
        BigDecimal contado) {}
