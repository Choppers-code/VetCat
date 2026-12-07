package com.vetcat.facturacion.service;

/** El ticket no existe en la clínica (404). */
public class TicketNoEncontradoException extends RuntimeException {

  public TicketNoEncontradoException() {
    super("No se encontró el ticket");
  }
}
