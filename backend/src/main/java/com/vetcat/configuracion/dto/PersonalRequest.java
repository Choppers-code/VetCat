package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.Set;
import java.util.UUID;

/** Alta de una persona en el personal de la clínica (CON-002). */
public record PersonalRequest(
    @NotNull(message = "La persona es obligatoria") UUID keycloakId,
    @NotEmpty(message = "Indica al menos un rol") Set<String> roles,
    @Size(max = 120, message = "El nombre admite hasta 120 caracteres") String nombre) {

  public PersonalRequest(UUID keycloakId, Set<String> roles) {
    this(keycloakId, roles, null);
  }
}
