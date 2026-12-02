package com.vetcat.planes.service;

/** El periodo del pago no es válido (PLA-006, 422). */
public class PagoPlanInvalidoException extends RuntimeException {

  public PagoPlanInvalidoException(String mensaje) {
    super(mensaje);
  }
}
