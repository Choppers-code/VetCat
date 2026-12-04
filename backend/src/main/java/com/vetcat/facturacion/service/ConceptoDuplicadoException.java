package com.vetcat.facturacion.service;

/** Ya existe un concepto con ese nombre (FAC-001, 409). */
public class ConceptoDuplicadoException extends RuntimeException {

  public ConceptoDuplicadoException(String nombre) {
    super("Ya existe un concepto con el nombre " + nombre);
  }
}
