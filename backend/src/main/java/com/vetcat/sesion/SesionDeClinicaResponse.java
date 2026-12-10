package com.vetcat.sesion;

import java.util.List;

/**
 * Token de tenant ya emitido, con lo necesario para que la app sepa en qué clínica está.
 *
 * @param token el JWT que la app manda en las peticiones de negocio
 * @param funciones funciones del plan que la clínica tiene activas, ya con sus requisitos; la app
 *     las usa para ocultar opciones, el backend las vuelve a comprobar en cada petición
 */
public record SesionDeClinicaResponse(
    String token, Long clinicaId, String nombre, List<String> roles, List<String> funciones) {}
