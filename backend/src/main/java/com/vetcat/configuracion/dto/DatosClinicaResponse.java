package com.vetcat.configuracion.dto;

/** Datos generales de la clínica del token (CON-001). La zona horaria es de solo lectura. */
public record DatosClinicaResponse(
    String nombre,
    String direccion,
    String telefono,
    String correo,
    String horarioAtencion,
    String zonaHoraria) {}
