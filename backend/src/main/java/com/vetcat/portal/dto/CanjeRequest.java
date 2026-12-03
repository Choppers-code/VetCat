package com.vetcat.portal.dto;

import jakarta.validation.constraints.NotBlank;

/** Código que la persona escribe, con o sin guion. */
public record CanjeRequest(@NotBlank(message = "El código es obligatorio") String codigo) {}
