package com.vetcat.portal.service;

/** Este propietario ya está vinculado a otra cuenta. */
public class PropietarioYaVinculadoException extends RuntimeException {

  public PropietarioYaVinculadoException() {
    super("Este propietario ya está vinculado a otra cuenta");
  }
}
