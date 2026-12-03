package com.vetcat.expediente.dto;

/** Respuesta de una escritura: sin contenido clínico, para que leer pase por la auditoría. */
public record ConsultaEscrituraResponse(Long id, String estado, int numeroVersion) {}
