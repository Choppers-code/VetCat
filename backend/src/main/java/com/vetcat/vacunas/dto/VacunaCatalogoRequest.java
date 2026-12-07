package com.vetcat.vacunas.dto;

import com.vetcat.mascotas.entity.Especie;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record VacunaCatalogoRequest(
    @NotBlank @Size(max = 120) String nombre,
    @NotNull Especie especie,
    @NotNull @Positive Integer intervaloDias,
    @Positive Long conceptoId,
    Boolean activo) {}
