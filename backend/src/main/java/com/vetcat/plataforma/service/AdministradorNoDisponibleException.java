package com.vetcat.plataforma.service;

/** El alta necesita registrar al administrador y Keycloak no está disponible (503, #465). */
public class AdministradorNoDisponibleException extends RuntimeException {

  public AdministradorNoDisponibleException() {
    super(
        "El alta de clínicas no está disponible: no se pudo registrar al administrador en Keycloak");
  }
}
