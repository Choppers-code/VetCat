package com.vetcat.notificaciones.service;

import org.springframework.http.HttpStatus;

/** Error de la bandeja con el estado HTTP que le corresponde. */
public class NotificacionException extends RuntimeException {

  private final HttpStatus estado;

  public NotificacionException(HttpStatus estado, String mensaje) {
    super(mensaje);
    this.estado = estado;
  }

  public HttpStatus getEstado() {
    return estado;
  }
}
