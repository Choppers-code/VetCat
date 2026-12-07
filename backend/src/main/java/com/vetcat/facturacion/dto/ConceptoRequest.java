package com.vetcat.facturacion.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;

/** Datos de un concepto del catálogo de caja (FAC-001). */
public record ConceptoRequest(
    @NotBlank(message = "El nombre es obligatorio")
        @Size(max = 120, message = "El nombre admite hasta 120 caracteres")
        String nombre,
    @NotNull(message = "El tipo es obligatorio")
        @Pattern(regexp = "SERVICIO|PRODUCTO", message = "El tipo es SERVICIO o PRODUCTO")
        String tipo,
    @NotNull(message = "El precio es obligatorio")
        @DecimalMin(value = "0.00", message = "El precio no puede ser negativo")
        @Digits(integer = 10, fraction = 2, message = "El precio admite hasta dos decimales")
        BigDecimal precio,
    Boolean activo) {}
