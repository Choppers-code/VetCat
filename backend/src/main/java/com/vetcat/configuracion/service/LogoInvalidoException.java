package com.vetcat.configuracion.service;

/** El logo no es PNG o JPG, o pasa de 500 KB (CON-010, 422). */
public class LogoInvalidoException extends RuntimeException {

  public LogoInvalidoException(String mensaje) {
    super(mensaje);
  }
}
