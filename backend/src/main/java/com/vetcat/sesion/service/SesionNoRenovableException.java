package com.vetcat.sesion.service;

/** El token de refresco venció o fue revocado (401): hay que volver a iniciar sesión. */
public class SesionNoRenovableException extends RuntimeException {

  public SesionNoRenovableException() {
    super("La sesión ya no es válida");
  }
}
