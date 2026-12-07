package com.vetcat.facturacion.service;

/** No hay turno abierto que cerrar (FAC-010, 422). */
public class TurnoCerradoException extends RuntimeException {

  public TurnoCerradoException() {
    super("No hay un turno de caja abierto");
  }
}
