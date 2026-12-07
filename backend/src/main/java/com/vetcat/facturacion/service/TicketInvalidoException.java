package com.vetcat.facturacion.service;

/** El ticket no se puede crear o cobrar así (FAC-002 a FAC-004, 422). */
public class TicketInvalidoException extends RuntimeException {

  public TicketInvalidoException(String mensaje) {
    super(mensaje);
  }
}
