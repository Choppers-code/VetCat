package com.vetcat.plataforma.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Datos administrativos que el super_admin cambia de una clínica (CLI-003). */
public record EditarClinicaRequest(
    @NotBlank(message = "El nombre de la clínica es obligatorio")
        @Size(max = 100, message = "El nombre de la clínica admite hasta 100 caracteres")
        String nombre,
    @Email(message = "El correo de contacto no es válido")
        @Size(max = 200, message = "El correo de contacto admite hasta 200 caracteres")
        String correoContacto,
    @Size(max = 30, message = "El teléfono de contacto admite hasta 30 caracteres")
        String telefonoContacto,
    @NotBlank(message = "La zona horaria es obligatoria") String zonaHoraria) {}
