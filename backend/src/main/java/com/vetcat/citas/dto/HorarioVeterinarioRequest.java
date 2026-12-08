package com.vetcat.citas.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.time.LocalTime;

public record HorarioVeterinarioRequest(
    @NotNull @Positive Long veterinarioId,
    @NotNull @Min(1) @Max(7) Short diaSemana,
    @NotNull LocalTime horaInicio,
    @NotNull LocalTime horaFin,
    Boolean activo) {}
