package com.vetcat.plataforma.dto;

import jakarta.validation.constraints.Size;

/** Datos para dar de alta una clínica y a su administrador (CLI-001 y CLI-002). */
public record AltaClinicaRequest(
    String nombre,
    String correoContacto,
    String telefonoContacto,
    String zonaHoraria,
    @Size(max = 120, message = "El nombre del administrador admite hasta 120 caracteres")
        String nombreAdministrador,
    String correoAdministrador,
    Long planId) {

  /** Compatibilidad con las altas anteriores al plan obligatorio (PLA-002). */
  public AltaClinicaRequest(
      String nombre,
      String correoContacto,
      String telefonoContacto,
      String zonaHoraria,
      String nombreAdministrador,
      String correoAdministrador) {
    this(
        nombre,
        correoContacto,
        telefonoContacto,
        zonaHoraria,
        nombreAdministrador,
        correoAdministrador,
        null);
  }
}
