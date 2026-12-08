package com.vetcat.plataforma;

import com.vetcat.plataforma.service.AdministradorNoDisponibleException;
import com.vetcat.plataforma.service.ClinicaInvalidaException;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import com.vetcat.plataforma.service.TransicionDeClinicaInvalidaException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de la administración de plataforma. */
@RestControllerAdvice
public class PlataformaExceptionHandler {

  @ExceptionHandler(ClinicaNoEncontradaException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> clinicaNoEncontrada(ClinicaNoEncontradaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(TransicionDeClinicaInvalidaException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> transicionInvalida(TransicionDeClinicaInvalidaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(AdministradorNoDisponibleException.class)
  @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
  public Sobre<Void> administradorNoDisponible(AdministradorNoDisponibleException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(ClinicaInvalidaException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> clinicaInvalida(ClinicaInvalidaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
