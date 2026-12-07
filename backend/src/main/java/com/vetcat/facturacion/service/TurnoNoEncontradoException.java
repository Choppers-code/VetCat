package com.vetcat.facturacion.service;

/** El turno no existe en la clínica activa (FAC-010). */
public class TurnoNoEncontradoException extends RuntimeException {

  public TurnoNoEncontradoException() {
    super("No se encontró el turno");
  }
}
