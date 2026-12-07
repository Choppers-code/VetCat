package com.vetcat.facturacion.dto;

import java.math.BigDecimal;

/** Concepto del catálogo de caja. */
public record ConceptoResponse(
    Long id, String nombre, String tipo, BigDecimal precio, boolean activo) {}
