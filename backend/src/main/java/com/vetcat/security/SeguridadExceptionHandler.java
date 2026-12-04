package com.vetcat.security;

import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Token de tenant inválido o vencido; no se filtra el motivo técnico. */
@RestControllerAdvice
public class SeguridadExceptionHandler {

  @ExceptionHandler(TokenTenantInvalidoException.class)
  @ResponseStatus(HttpStatus.UNAUTHORIZED)
  public Sobre<Void> tokenInvalido(TokenTenantInvalidoException excepcion) {
    return Sobre.error("La sesión no es válida");
  }
}
