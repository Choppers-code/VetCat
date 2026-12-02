package com.vetcat.plataforma.service;

/** El plan no existe o está inactivo; no se puede asignar ni usar en un alta (PLA-002, 422). */
public class PlanNoDisponibleException extends RuntimeException {

  public PlanNoDisponibleException() {
    super("El plan no existe o está inactivo");
  }
}
