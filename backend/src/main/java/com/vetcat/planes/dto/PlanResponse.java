package com.vetcat.planes.dto;

import java.util.List;
import java.util.Map;

/** Plan del catálogo con sus funciones y límites; es lo que ve el super_admin. */
public record PlanResponse(
    Long id,
    String nombre,
    String descripcion,
    boolean activo,
    List<String> funciones,
    Map<String, Integer> limites) {}
