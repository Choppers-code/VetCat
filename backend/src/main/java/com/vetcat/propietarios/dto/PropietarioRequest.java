package com.vetcat.propietarios.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/**
 * Datos para registrar o editar un propietario.
 *
 * @param confirmarDuplicado al registrar o editar, guarda la ficha aunque otro propietario ya tenga
 *     ese teléfono
 */
public record PropietarioRequest(
    @NotBlank(message = "El nombre es obligatorio")
        @Size(max = 150, message = "El nombre admite hasta 150 caracteres")
        String nombre,
    @NotBlank(message = "El teléfono es obligatorio")
        @Size(max = 30, message = "El teléfono admite hasta 30 caracteres")
        @Pattern(regexp = ".*[0-9].*", message = "El teléfono debe tener al menos un número")
        String telefono,
    // Vacío vale porque es opcional; si viene, sin espacios y con un punto en el dominio.
    @Email(regexp = "^$|[^\\s@]+@[^\\s@]+\\.[^\\s@]+", message = "El correo no es válido")
        @Size(max = 254, message = "El correo admite hasta 254 caracteres")
        String correo,
    @Size(max = 300, message = "La dirección admite hasta 300 caracteres") String direccion,
    // Envoltorio y no primitivo: el contrato lo hace opcional.
    Boolean confirmarDuplicado) {}
