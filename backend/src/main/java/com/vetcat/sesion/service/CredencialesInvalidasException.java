package com.vetcat.sesion.service;

/** Keycloak rechazó el correo o la contraseña (401). El mensaje nunca dice cuál falló. */
public class CredencialesInvalidasException extends RuntimeException {

  public CredencialesInvalidasException() {
    super("Credenciales inválidas");
  }
}
