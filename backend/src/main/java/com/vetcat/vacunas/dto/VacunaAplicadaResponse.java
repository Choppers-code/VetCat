package com.vetcat.vacunas.dto;

import java.time.LocalDate;

/** Aplicación vigente; {@code version} es el número de su última versión. */
public record VacunaAplicadaResponse(
    long id,
    long mascotaId,
    long vacunaId,
    LocalDate fechaAplicacion,
    long veterinarioId,
    String lote,
    String observaciones,
    LocalDate proximaDosisCalculada,
    LocalDate proximaDosis,
    boolean proximaDosisAjustada,
    int version) {}
