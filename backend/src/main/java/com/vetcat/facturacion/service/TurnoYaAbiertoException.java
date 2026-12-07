package com.vetcat.facturacion.service;

/** Ya hay un turno de caja abierto en la clínica (FAC-009, 409). */
public class TurnoYaAbiertoException extends RuntimeException {

  public TurnoYaAbiertoException() {
    super("Ya hay un turno de caja abierto");
  }
}
