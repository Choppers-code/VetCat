package com.vetcat.facturacion;

import com.vetcat.facturacion.service.ConceptoDuplicadoException;
import com.vetcat.facturacion.service.ConceptoNoEncontradoException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de caja con el sobre uniforme. */
@RestControllerAdvice
public class FacturacionExceptionHandler {

  @ExceptionHandler(ConceptoDuplicadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> conceptoDuplicado(ConceptoDuplicadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(ConceptoNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> conceptoNoEncontrado(ConceptoNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
