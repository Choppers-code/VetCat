package com.vetcat.plataforma.service;

/** El alta necesita registrar al administrador y ese puerto todavía no existe (503, #465). */
public class AdministradorNoDisponibleException extends RuntimeException {

  public AdministradorNoDisponibleException() {
    super("El alta de clínicas no está disponible: el registro del administrador aún no existe");
  }
}
