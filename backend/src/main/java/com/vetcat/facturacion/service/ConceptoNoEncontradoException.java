package com.vetcat.facturacion.service;

/** El concepto no existe en la clínica (404). */
public class ConceptoNoEncontradoException extends RuntimeException {

  public ConceptoNoEncontradoException() {
    super("No se encontró el concepto");
  }
}
