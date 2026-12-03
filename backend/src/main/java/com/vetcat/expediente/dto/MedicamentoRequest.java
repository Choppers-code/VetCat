package com.vetcat.expediente.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Medicamento de la receta de una versión (EXP-004). */
public record MedicamentoRequest(
    @NotBlank @Size(max = 200) String nombre,
    @NotBlank @Size(max = 100) String dosis,
    @NotBlank @Size(max = 100) String frecuencia,
    @NotBlank @Size(max = 100) String duracion,
    String indicaciones) {}
