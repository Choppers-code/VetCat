package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.NotEmpty;
import java.util.Set;

/** Roles de personal que reemplazan a los actuales de un miembro (CON-003). */
public record RolesRequest(@NotEmpty(message = "Indica al menos un rol") Set<String> roles) {}
