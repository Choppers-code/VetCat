package com.vetcat.portal.service;

/** La ficha no tiene correo registrado: no se puede invitar (IDA-007). */
public class PropietarioSinCorreoException extends RuntimeException {

  public PropietarioSinCorreoException() {
    super("El propietario no tiene correo registrado para invitarlo");
  }
}
