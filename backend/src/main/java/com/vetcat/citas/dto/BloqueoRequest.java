package com.vetcat.citas.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;

public record BloqueoRequest(
    @Positive Long veterinarioId,
    @Positive Long consultorioId,
    @NotNull OffsetDateTime inicio,
    @NotNull OffsetDateTime fin,
    @NotBlank @Size(max = 500) String motivo) {}
