package com.vetcat.portal.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.vetcat.mascotas.entity.Especie;
import java.math.BigDecimal;
import java.time.LocalDate;

/** Lo que el cliente ve de su mascota (POR-001); nada clínico ni notas internas. */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record MascotaPortalResponse(
    Long id,
    String nombre,
    Especie especie,
    String raza,
    LocalDate fechaNacimiento,
    BigDecimal pesoKg) {}
