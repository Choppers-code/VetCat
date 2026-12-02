package com.vetcat.planes.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.util.Set;

/** Datos para crear o editar un plan del catálogo (PLA-001). */
public record PlanRequest(
    @NotBlank(message = "El nombre del plan es obligatorio")
        @Size(max = 100, message = "El nombre admite hasta 100 caracteres")
        String nombre,
    @Size(max = 500, message = "La descripción admite hasta 500 caracteres") String descripcion,
    Boolean activo,
    Set<String> funciones,
    Map<String, Integer> limites) {}
