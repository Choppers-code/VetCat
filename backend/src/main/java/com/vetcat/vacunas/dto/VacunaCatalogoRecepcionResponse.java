package com.vetcat.vacunas.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.vetcat.mascotas.entity.Especie;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record VacunaCatalogoRecepcionResponse(String nombre, Especie especie, Integer existencia) {}
