package com.vetcat.plataforma.dto;

import jakarta.validation.constraints.NotBlank;

/** Confirmación de baja: el nombre escrito debe coincidir con el de la clínica (CLI-006). */
public record BajaClinicaRequest(
    @NotBlank(message = "Escribe el nombre de la clínica para confirmar la baja") String nombre) {}
