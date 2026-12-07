package com.vetcat.vacunas.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

/**
 * Corrección de una aplicación: los mismos datos más la última versión conocida. Mascota y vacuna
 * identifican la aplicación y no pueden cambiar.
 */
public record VacunaAplicacionVersionRequest(
    @NotNull @Positive Long mascotaId,
    @NotNull @Positive Long vacunaId,
    @NotNull @Min(1) Integer versionBase,
    @NotNull LocalDate fechaAplicacion,
    @Size(max = 100) String lote,
    String observaciones,
    LocalDate proximaDosis) {}
