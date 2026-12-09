package com.vetcat.security;

import com.vetcat.shared.Sobre;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de seguridad: token de tenant inválido o vencido y límite de peticiones. */
@RestControllerAdvice
public class SeguridadExceptionHandler {

  @ExceptionHandler(TokenTenantInvalidoException.class)
  @ResponseStatus(HttpStatus.UNAUTHORIZED)
  public Sobre<Void> tokenInvalido(TokenTenantInvalidoException excepcion) {
    return Sobre.error("La sesión no es válida");
  }

  @ExceptionHandler(LimiteExcedidoException.class)
  public ResponseEntity<Sobre<Void>> limite(LimiteExcedidoException excepcion) {
    return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS)
        .header(HttpHeaders.RETRY_AFTER, Long.toString(excepcion.segundosParaReintentar()))
        .body(Sobre.error("Demasiadas peticiones: espera un momento y vuelve a intentarlo"));
  }
}
