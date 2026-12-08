package com.vetcat.plataforma.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

/** Datos para dar de alta una clínica y a su administrador (CLI-001 y CLI-002). */
public record AltaClinicaRequest(
    @NotBlank(message = "El nombre de la clínica es obligatorio")
        @Size(max = 100, message = "El nombre de la clínica admite hasta 100 caracteres")
        String nombre,
    @Email(message = "El correo de contacto no es válido")
        @Size(max = 200, message = "El correo de contacto admite hasta 200 caracteres")
        String correoContacto,
    @Size(max = 30, message = "El teléfono de contacto admite hasta 30 caracteres")
        String telefonoContacto,
    @NotBlank(message = "La zona horaria es obligatoria") String zonaHoraria,
    @NotBlank(message = "El nombre del administrador es obligatorio")
        @Size(max = 120, message = "El nombre del administrador admite hasta 120 caracteres")
        String nombreAdministrador,
    @NotBlank(message = "El correo del administrador es obligatorio")
        @Email(message = "El correo del administrador no es válido")
        @Size(max = 200, message = "El correo del administrador admite hasta 200 caracteres")
        String correoAdministrador,
    @NotNull(message = "El plan es obligatorio") @Positive(message = "El plan no es válido")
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
