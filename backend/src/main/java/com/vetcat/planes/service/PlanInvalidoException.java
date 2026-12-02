package com.vetcat.planes.service;

/** El plan incluye una función o un límite que no cumplen las reglas (PLA-001, 422). */
public class PlanInvalidoException extends RuntimeException {

  public PlanInvalidoException(String mensaje) {
    super(mensaje);
  }
}
