package com.vetcat.facturacion;

import com.vetcat.facturacion.service.ConceptoDuplicadoException;
import com.vetcat.facturacion.service.ConceptoNoEncontradoException;
import com.vetcat.facturacion.service.TicketInvalidoException;
import com.vetcat.facturacion.service.TicketNoEncontradoException;
import com.vetcat.facturacion.service.TurnoCerradoException;
import com.vetcat.facturacion.service.TurnoNoEncontradoException;
import com.vetcat.facturacion.service.TurnoYaAbiertoException;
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

  @ExceptionHandler(TicketInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> ticketInvalido(TicketInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TicketNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> ticketNoEncontrado(TicketNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TurnoYaAbiertoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> turnoYaAbierto(TurnoYaAbiertoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TurnoCerradoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> turnoCerrado(TurnoCerradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TurnoNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> turnoNoEncontrado(TurnoNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(ConceptoNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> conceptoNoEncontrado(ConceptoNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
