package com.vetcat.portal.service;

/** El código no es válido o ya venció. */
public class CodigoInvalidoException extends RuntimeException {

  public CodigoInvalidoException() {
    super("El código no es válido o ya venció");
  }
}
