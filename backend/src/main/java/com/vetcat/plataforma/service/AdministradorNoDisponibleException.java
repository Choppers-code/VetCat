package com.vetcat.plataforma.service;

/**
 * El alta necesita registrar al administrador y Keycloak no está disponible (503, #465).
 *
 * <p>El mensaje es siempre el mismo: la causa viaja en la cadena de excepciones para el log, pero
 * nunca se devuelve al cliente.
 */
public class AdministradorNoDisponibleException extends RuntimeException {

  private static final String MENSAJE =
      "El alta de clínicas no está disponible: no se pudo registrar al administrador en Keycloak";

  public AdministradorNoDisponibleException() {
    super(MENSAJE);
  }

  public AdministradorNoDisponibleException(Throwable causa) {
    super(MENSAJE, causa);
  }
}
