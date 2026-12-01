package com.vetcat.propietarios.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.vetcat.mascotas.dto.MascotaResponse;
import java.util.List;

/**
 * Ficha de un propietario con sus mascotas activas. Los opcionales vacíos no se envían.
 *
 * <p>La dirección solo viaja si el plan incluye {@code visitas_domicilio} (PRO-003).
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record PropietarioResponse(
    Long id,
    String nombre,
    String telefono,
    String correo,
    String direccion,
    boolean activo,
    List<MascotaResponse> mascotas) {}
