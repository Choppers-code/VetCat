package com.vetcat.plataforma.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

/** Detalle administrativo y operativo de una clínica, nunca datos clínicos (CLI-008). */
public record ClinicaDetalleResponse(
    Long id,
    String nombre,
    String estado,
    String correoContacto,
    String telefonoContacto,
    String zonaHoraria,
    String plan,
    LocalDate vigenteHasta,
    Instant creadaEn,
    Instant ultimaActividad,
    long usuariosActivos,
    long mascotasActivas,
    List<UsoDelPlanResponse> limites) {}
