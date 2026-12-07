package com.vetcat.vacunas.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

/** Aplicación de una vacuna: la fecha manda el cálculo y la próxima dosis es un ajuste opcional. */
public record VacunaAplicacionRequest(
    @NotNull @Positive Long mascotaId,
    @NotNull @Positive Long vacunaId,
    @NotNull LocalDate fechaAplicacion,
    @Size(max = 100) String lote,
    String observaciones,
    LocalDate proximaDosis) {}
