package com.vetcat.vacunas;

import com.vetcat.shared.Sobre;
import com.vetcat.vacunas.service.VacunasException;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class VacunasExceptionHandler {

  @ExceptionHandler(VacunasException.class)
  public ResponseEntity<Sobre<Void>> vacuna(VacunasException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }
}
