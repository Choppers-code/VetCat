package com.vetcat.planes.service;

/** Ya existe un plan con ese nombre (PLA-001, 409). */
public class PlanNombreDuplicadoException extends RuntimeException {

  public PlanNombreDuplicadoException(String nombre) {
    super("Ya existe un plan con el nombre " + nombre);
  }
}
