package com.vetcat.sesion;

import com.vetcat.sesion.service.CredencialesInvalidasException;
import com.vetcat.sesion.service.CuentaNoActivadaException;
import com.vetcat.sesion.service.KeycloakNoDisponibleException;
import com.vetcat.sesion.service.SesionNoRenovableException;
import com.vetcat.shared.Sobre;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/**
 * Errores de sesión con el sobre uniforme: acceso a la clínica, login propio y renovación
 * (ADR-0013).
 */
@RestControllerAdvice
public class SesionExceptionHandler {

  @ExceptionHandler(SinAccesoALaClinicaException.class)
  @ResponseStatus(HttpStatus.FORBIDDEN)
  public Sobre<Void> sinAcceso(SinAccesoALaClinicaException excepcion) {
    return Sobre.error(excepcion.getMessage());
  }

  /** El mismo mensaje exista o no el correo: no se revela qué falló. */
  @ExceptionHandler(CredencialesInvalidasException.class)
  @ResponseStatus(HttpStatus.UNAUTHORIZED)
  public Sobre<Void> credencialesInvalidas(CredencialesInvalidasException excepcion) {
    return Sobre.error("Correo o contraseña incorrectos");
  }

  /**
   * La contraseña fue correcta pero la cuenta tiene acciones pendientes: no es un 401 de
   * credenciales y no revela si el correo existe.
   */
  @ExceptionHandler(CuentaNoActivadaException.class)
  @ResponseStatus(HttpStatus.FORBIDDEN)
  public Sobre<Void> cuentaNoActivada(CuentaNoActivadaException excepcion) {
    return Sobre.error(
        "Tu cuenta aún no está activada. Revisa tu correo o pide que te reenvíen la invitación");
  }

  @ExceptionHandler(SesionNoRenovableException.class)
  @ResponseStatus(HttpStatus.UNAUTHORIZED)
  public Sobre<Void> sesionNoRenovable(SesionNoRenovableException excepcion) {
    return Sobre.error("La sesión ya no es válida");
  }

  @ExceptionHandler(KeycloakNoDisponibleException.class)
  @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
  public Sobre<Void> keycloakNoDisponible(KeycloakNoDisponibleException excepcion) {
    return Sobre.error("El inicio de sesión no está disponible");
  }
}
