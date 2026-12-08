package com.vetcat.configuracion.service;

/**
 * No se pudo registrar a la persona en Keycloak (503).
 *
 * <p>La causa viaja en la cadena de excepciones para el log, pero nunca se devuelve al cliente.
 */
public class PersonalNoDisponibleException extends RuntimeException {

  private static final String MENSAJE =
      "El alta de personal no está disponible: Keycloak no respondió";

  public PersonalNoDisponibleException(Throwable causa) {
    super(MENSAJE, causa);
  }
}
