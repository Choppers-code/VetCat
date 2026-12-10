package com.vetcat.sesion.dto;

import jakarta.validation.constraints.NotBlank;

/**
 * Token de refresco que se revoca al cerrar sesión.
 *
 * @param refresco token que devolvió el login
 */
public record CierreRequest(
    @NotBlank(message = "El token de refresco es obligatorio") String refresco) {}
