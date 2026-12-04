package com.vetcat.mascotas;

import com.vetcat.mascotas.service.CitasFuturasException;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.mascotas.service.PropietarioInactivoException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de mascotas con el sobre uniforme. */
@RestControllerAdvice
public class MascotasExceptionHandler {

  @ExceptionHandler(MascotaNoEncontradaException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> mascotaNoEncontrada(MascotaNoEncontradaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(CitasFuturasException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> citasFuturas(CitasFuturasException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PropietarioInactivoException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> propietarioInactivo(PropietarioInactivoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
