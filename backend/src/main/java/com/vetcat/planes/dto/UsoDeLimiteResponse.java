package com.vetcat.planes.dto;

/** Uso actual de un recurso limitado por el plan (PLA-005). */
public record UsoDeLimiteResponse(String recurso, int maximo, long uso) {}
