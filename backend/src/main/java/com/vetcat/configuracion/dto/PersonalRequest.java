package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.util.Set;
import java.util.UUID;

/** Alta de una persona en el personal de la clínica (CON-002). */
public record PersonalRequest(
    @NotNull(message = "La persona es obligatoria") UUID keycloakId,
    @NotEmpty(message = "Indica al menos un rol") Set<String> roles) {}
