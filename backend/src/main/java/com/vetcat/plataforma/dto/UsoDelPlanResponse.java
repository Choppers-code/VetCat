package com.vetcat.plataforma.dto;

/** Uso de un recurso frente al límite del plan de la clínica (CLI-008). */
public record UsoDelPlanResponse(String recurso, int maximo, long uso) {}
