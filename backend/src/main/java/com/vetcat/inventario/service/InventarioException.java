package com.vetcat.inventario.service;

import org.springframework.http.HttpStatus;

public class InventarioException extends RuntimeException {

  private final HttpStatus estado;

  public InventarioException(HttpStatus estado, String mensaje) {
    super(mensaje);
    this.estado = estado;
  }

  public HttpStatus getEstado() {
    return estado;
  }
}
