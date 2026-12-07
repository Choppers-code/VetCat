package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import java.util.Set;

/** Roles y datos de un miembro del personal (CON-003). */
public record RolesRequest(
    @NotEmpty(message = "Indica al menos un rol") Set<String> roles,
    @Size(max = 120, message = "El nombre admite hasta 120 caracteres") String nombre) {

  public RolesRequest(Set<String> roles) {
    this(roles, null);
  }
}
