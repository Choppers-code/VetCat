package com.vetcat.plataforma.service;

/** No existe una clínica con ese id (404). */
public class ClinicaNoEncontradaException extends RuntimeException {

  public ClinicaNoEncontradaException() {
    super("La clínica no existe");
  }
}
