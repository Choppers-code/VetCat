package com.vetcat.sesion.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;

/**
 * Credenciales que la persona escribe en la pantalla de VetCat (IDA-001, ADR-0013).
 *
 * <p>Nunca se registran ni se guardan: la API las canjea en Keycloak y las olvida.
 *
 * @param correo correo de la cuenta
 * @param contrasena contraseña en claro, solo en tránsito por HTTPS
 */
public record SesionRequest(
    @NotBlank(message = "El correo es obligatorio") @Email(message = "El correo no es válido")
        String correo,
    @NotBlank(message = "La contraseña es obligatoria") String contrasena) {}
