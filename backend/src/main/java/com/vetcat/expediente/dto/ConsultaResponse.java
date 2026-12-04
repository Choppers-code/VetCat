package com.vetcat.expediente.dto;

import java.time.Instant;

/** Consulta con su última versión; {@code version} es nula si todavía no se guardó ninguna. */
public record ConsultaResponse(
    Long id,
    Long mascotaId,
    Long citaId,
    String estado,
    Instant abiertaEn,
    Instant cerradaEn,
    ConsultaVersionResponse version) {}
