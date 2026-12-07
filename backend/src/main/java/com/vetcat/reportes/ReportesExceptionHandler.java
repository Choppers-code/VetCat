package com.vetcat.reportes;

import com.vetcat.reportes.service.RangoDeReporteInvalidoException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de reportes: rango de fechas inválido. */
@RestControllerAdvice
public class ReportesExceptionHandler {

  @ExceptionHandler(RangoDeReporteInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> rangoDeReporteInvalido(RangoDeReporteInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
