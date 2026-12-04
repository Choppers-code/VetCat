package com.vetcat.configuracion.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Datos generales que el clinica_admin puede editar (CON-001).
 *
 * <p>La zona horaria no está: la fija el super_admin (CLI-003) y aquí solo se devuelve.
 */
public record DatosClinicaRequest(
    @NotBlank(message = "El nombre es obligatorio")
        @Size(max = 100, message = "El nombre admite hasta 100 caracteres")
        String nombre,
    @Size(max = 300, message = "La dirección admite hasta 300 caracteres") String direccion,
    @Size(max = 30, message = "El teléfono admite hasta 30 caracteres") String telefono,
    @Email(message = "El correo no es válido")
        @Size(max = 200, message = "El correo admite hasta 200 caracteres")
        String correo,
    @Size(max = 200, message = "El horario admite hasta 200 caracteres") String horarioAtencion) {}
