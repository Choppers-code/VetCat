package com.vetcat.vacunas.dto;

import com.vetcat.mascotas.entity.Especie;

public record VacunaCatalogoResponse(
    long id, String nombre, Especie especie, int intervaloDias, boolean activo, Long conceptoId) {}
