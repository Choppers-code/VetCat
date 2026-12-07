package com.vetcat.plataforma.dto;

import java.time.Instant;
import java.time.LocalDate;

/** Clínica en el listado de la consola, con su plan, vigencia y uso (CLI-001 y CLI-007). */
public record ClinicaDePlataformaResponse(
    Long id,
    String nombre,
    String estado,
    String plan,
    LocalDate vigenteHasta,
    Instant creadaEn,
    long usuariosActivos,
    long mascotasActivas) {}
