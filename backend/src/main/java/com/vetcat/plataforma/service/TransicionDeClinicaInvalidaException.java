package com.vetcat.plataforma.service;

/** Un cambio de estado que la máquina de estados de la clínica no admite (409). */
public class TransicionDeClinicaInvalidaException extends RuntimeException {

  public TransicionDeClinicaInvalidaException(String estadoActual, String estadoNuevo) {
    super(
        "BAJA".equals(estadoActual) && "ACTIVA".equals(estadoNuevo)
            ? "La clínica está dada de baja y no se puede reactivar"
            : "No se puede pasar de " + estadoActual + " a " + estadoNuevo);
  }
}
