package com.vetcat.citas.dto;

import java.time.LocalTime;

public record HorarioVeterinarioResponse(
    Long id,
    Long veterinarioId,
    Short diaSemana,
    LocalTime horaInicio,
    LocalTime horaFin,
    boolean activo) {}
