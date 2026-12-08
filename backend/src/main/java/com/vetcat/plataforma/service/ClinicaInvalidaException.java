package com.vetcat.plataforma.service;

/** Datos de clínica que no se pueden aceptar (422); hereda de IAE para las altas directas. */
public class ClinicaInvalidaException extends IllegalArgumentException {

  public ClinicaInvalidaException(String mensaje) {
    super(mensaje);
  }
}
