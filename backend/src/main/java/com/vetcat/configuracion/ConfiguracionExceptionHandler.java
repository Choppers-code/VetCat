package com.vetcat.configuracion;

import com.vetcat.configuracion.service.AutoasignacionDeRolesException;
import com.vetcat.configuracion.service.LogoInvalidoException;
import com.vetcat.configuracion.service.MiembroNoEncontradoException;
import com.vetcat.configuracion.service.PersonalInvalidoException;
import com.vetcat.configuracion.service.PersonalNoDisponibleException;
import com.vetcat.configuracion.service.UltimoAdministradorException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/** Errores de configuración: personal, roles y logo. */
@RestControllerAdvice
public class ConfiguracionExceptionHandler {

  @ExceptionHandler(AutoasignacionDeRolesException.class)
  @ResponseStatus(HttpStatus.FORBIDDEN)
  public Sobre<Void> autoasignacion(AutoasignacionDeRolesException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(MiembroNoEncontradoException.class)
  @ResponseStatus(HttpStatus.NOT_FOUND)
  public Sobre<Void> miembroNoEncontrado(MiembroNoEncontradoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PersonalInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> personalInvalido(PersonalInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(UltimoAdministradorException.class)
  @ResponseStatus(HttpStatus.CONFLICT)
  public Sobre<Void> ultimoAdministrador(UltimoAdministradorException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(LogoInvalidoException.class)
  @ResponseStatus(HttpStatus.UNPROCESSABLE_CONTENT)
  public Sobre<Void> logoInvalido(LogoInvalidoException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  @ExceptionHandler(PersonalNoDisponibleException.class)
  @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
  public Sobre<Void> personalNoDisponible(PersonalNoDisponibleException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }
}
