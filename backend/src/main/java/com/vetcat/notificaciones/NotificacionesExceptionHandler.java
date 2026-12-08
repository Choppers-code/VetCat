package com.vetcat.notificaciones;

import com.vetcat.notificaciones.service.NotificacionException;
import com.vetcat.shared.Sobre;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de notificaciones con el sobre uniforme y el estado de la excepción. */
@RestControllerAdvice
public class NotificacionesExceptionHandler {

  @ExceptionHandler(NotificacionException.class)
  public ResponseEntity<Sobre<Void>> notificacion(NotificacionException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }
}
