package com.vetcat.sesion.dto;

import jakarta.validation.constraints.NotBlank;

/**
 * Token de refresco con el que se renueva la sesión.
 *
 * @param refresco token que devolvió el login
 */
public record RenovacionRequest(
    @NotBlank(message = "El token de refresco es obligatorio") String refresco) {}
