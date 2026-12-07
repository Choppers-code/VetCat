package com.vetcat.facturacion.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

/** Fondo con el que se abre el turno (FAC-009). */
public record AbrirTurnoRequest(
    @NotNull(message = "El fondo es obligatorio")
        @DecimalMin(value = "0.00", message = "El fondo no puede ser negativo")
        @Digits(integer = 10, fraction = 2, message = "El fondo admite hasta dos decimales")
        BigDecimal fondo) {}
