package com.vetcat.correo.service;

/**
 * El correo no está disponible: falta configuración o el SMTP falló (#529).
 *
 * <p>El mensaje es siempre el mismo. La causa viaja en la cadena de excepciones para el log, pero
 * nunca se devuelve al cliente: puede traer direcciones o el cuerpo del mensaje.
 */
public class CorreoNoDisponibleException extends RuntimeException {

  private static final String MENSAJE =
      "El envío de correo no está disponible: no se pudo enviar la invitación";

  public CorreoNoDisponibleException() {
    super(MENSAJE);
  }

  public CorreoNoDisponibleException(Throwable causa) {
    super(MENSAJE, causa);
  }
}
