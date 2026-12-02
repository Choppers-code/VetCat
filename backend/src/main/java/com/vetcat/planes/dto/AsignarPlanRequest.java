package com.vetcat.planes.dto;

import jakarta.validation.constraints.NotNull;

/** Plan que se asigna a una clínica; solo lo usa el super_admin (PLA-002). */
public record AsignarPlanRequest(@NotNull(message = "El plan es obligatorio") Long planId) {}
