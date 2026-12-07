package com.vetcat.facturacion.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Motivo de la cancelación de un ticket (FAC-006). */
public record CancelarTicketRequest(
    @NotBlank(message = "El motivo es obligatorio")
        @Size(max = 300, message = "El motivo admite hasta 300 caracteres")
        String motivo) {}
