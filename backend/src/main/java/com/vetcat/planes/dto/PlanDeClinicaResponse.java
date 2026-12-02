package com.vetcat.planes.dto;

import java.util.List;

/** Plan de la clínica con su vigencia y el uso frente a cada límite (PLA-005). */
public record PlanDeClinicaResponse(
    String nombre,
    List<String> funciones,
    VigenciaResponse vigencia,
    List<UsoDeLimiteResponse> limites) {}
