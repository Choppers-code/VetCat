package com.vetcat.planes.dto;

/** Resultado de asignar un plan a una clínica. */
public record PlanAsignadoResponse(
    Long clinicaId, String clinicaNombre, Long planId, String planNombre) {}
