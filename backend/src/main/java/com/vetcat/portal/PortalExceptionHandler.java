package com.vetcat.portal;

import com.vetcat.portal.service.CodigoInvalidoException;
import com.vetcat.portal.service.PropietarioYaVinculadoException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores del portal del cliente. */
@RestControllerAdvice
public class PortalExceptionHandler {

  @ExceptionHandler(CodigoInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> codigoInvalido(CodigoInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PropietarioYaVinculadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> propietarioYaVinculado(PropietarioYaVinculadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
