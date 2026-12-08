package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import java.util.Set;

/**
 * Alta de una persona en el personal de la clínica por correo (CON-002).
 *
 * <p>No lleva identificador de Keycloak: la cuenta se busca o se crea por el correo.
 */
public record PersonalRequest(
    @NotBlank(message = "El correo es obligatorio")
        @Email(message = "El correo no es válido")
        @Size(max = 255, message = "El correo admite hasta 255 caracteres")
        String correo,
    @NotEmpty(message = "Indica al menos un rol") Set<String> roles,
    @NotBlank(message = "El nombre es obligatorio")
        @Size(max = 120, message = "El nombre admite hasta 120 caracteres")
        String nombre) {}
