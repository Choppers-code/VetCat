package com.vetcat.propietarios;

import com.vetcat.propietarios.service.PropietarioNoEncontradoException;
import com.vetcat.propietarios.service.TelefonoDuplicadoException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de propietarios con el sobre uniforme. */
@RestControllerAdvice
public class PropietariosExceptionHandler {

  @ExceptionHandler(PropietarioNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> noEncontrado(PropietarioNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TelefonoDuplicadoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> duplicado(TelefonoDuplicadoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
