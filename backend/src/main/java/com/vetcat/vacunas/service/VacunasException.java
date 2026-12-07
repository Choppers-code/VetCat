package com.vetcat.vacunas.service;

import org.springframework.http.HttpStatus;

public class VacunasException extends RuntimeException {

  private final HttpStatus estado;

  public VacunasException(HttpStatus estado, String mensaje) {
    super(mensaje);
    this.estado = estado;
  }

  public HttpStatus getEstado() {
    return estado;
  }
}
