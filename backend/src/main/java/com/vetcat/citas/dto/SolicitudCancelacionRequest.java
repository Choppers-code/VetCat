package com.vetcat.citas.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record SolicitudCancelacionRequest(@NotBlank @Size(max = 500) String motivo) {}
