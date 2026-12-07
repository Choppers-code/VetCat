package com.vetcat.facturacion.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

/** Cobro en efectivo: lo que entrega el cliente (FAC-004). */
public record EmitirTicketRequest(
    @NotNull(message = "El efectivo recibido es obligatorio")
        @DecimalMin(value = "0.00", message = "El efectivo no puede ser negativo")
        @Digits(integer = 10, fraction = 2, message = "El efectivo admite hasta dos decimales")
        BigDecimal recibido) {}
