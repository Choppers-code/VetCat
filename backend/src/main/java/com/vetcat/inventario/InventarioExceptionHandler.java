package com.vetcat.inventario;

import com.vetcat.inventario.service.InventarioException;
import com.vetcat.shared.Sobre;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de inventario con el estado que trae la excepción. */
@RestControllerAdvice
public class InventarioExceptionHandler {

  @ExceptionHandler(InventarioException.class)
  public ResponseEntity<Sobre<Void>> inventario(InventarioException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }
}
