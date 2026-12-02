package com.vetcat.mascotas.service;

/** Una mascota no puede quedar activa bajo un propietario dado de baja. */
public class PropietarioInactivoException extends RuntimeException {

  public PropietarioInactivoException() {
    super("Reactiva primero al propietario de la mascota");
  }
}
