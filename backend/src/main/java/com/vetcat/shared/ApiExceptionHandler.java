package com.vetcat.shared;

import jakarta.validation.ConstraintViolationException;
import java.util.Comparator;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

/**
 * Lo transversal del sobre: entrada inválida y los errores de agenda, que llevan su estado.
 *
 * <p>Cada módulo tiene su propio consejo con sus excepciones, para que añadir un error no toque
 * este archivo.
 */
@RestControllerAdvice
public class ApiExceptionHandler {

  /** Entrada que no supera {@code @Valid}: se informa el primer campo, en orden alfabético. */
  @ExceptionHandler(MethodArgumentNotValidException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> entradaInvalida(MethodArgumentNotValidException excepcion) {
    String mensaje =
        excepcion.getBindingResult().getFieldErrors().stream()
            .sorted(Comparator.comparing(FieldError::getField))
            // Un fallo de conversión trae nombres de clases Java: no sale al cliente.
            .map(e -> e.isBindingFailure() ? "La entrada no es válida" : e.getDefaultMessage())
            .findFirst()
            .orElse("La entrada no es válida");
    return Sobre.error(mensaje);
  }

  /** Cuerpo que no se puede leer: el motivo técnico no sale al cliente. */
  @ExceptionHandler(HttpMessageNotReadableException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> cuerpoIlegible(HttpMessageNotReadableException excepcion) {
    return Sobre.error("La entrada no es válida");
  }

  @ExceptionHandler({
    ConstraintViolationException.class,
    MethodArgumentTypeMismatchException.class,
    MissingServletRequestParameterException.class
  })
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> parametroInvalido(Exception excepcion) {
    return Sobre.error("La entrada no es válida");
  }

  @ExceptionHandler(AgendaException.class)
  public ResponseEntity<Sobre<Void>> agenda(AgendaException excepcion) {
    return ResponseEntity.status(excepcion.getEstado()).body(Sobre.error(excepcion.getMessage()));
  }
}
