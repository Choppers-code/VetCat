package com.vetcat.expediente.dto;

public record MedicamentoResponse(
    String nombre, String dosis, String frecuencia, String duracion, String indicaciones) {}
