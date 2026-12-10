package com.vetcat.sesion.service;

/**
 * Keycloak no respondió o rechazó la configuración (503). No es culpa de quien intenta entrar y el
 * mensaje no lleva detalles técnicos.
 */
public class KeycloakNoDisponibleException extends RuntimeException {

  public KeycloakNoDisponibleException(String mensaje) {
    super(mensaje);
  }

  public KeycloakNoDisponibleException(Throwable causa) {
    super("Keycloak no disponible", causa);
  }
}
