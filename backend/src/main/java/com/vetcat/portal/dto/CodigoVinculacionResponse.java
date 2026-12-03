package com.vetcat.portal.dto;

import java.time.Instant;

/** El código en claro se muestra una sola vez: después solo existe su resumen. */
public record CodigoVinculacionResponse(String codigo, Instant expiraEn) {}
