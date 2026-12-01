package com.vetcat.planes.service;

/** La clínica no tiene plan, o el plan no incluye la función o su requisito (PLA-004, 422). */
public class FuncionNoDisponibleException extends RuntimeException {

  public FuncionNoDisponibleException(String funcion, String plan, String requisito) {
    super(mensaje(funcion, plan, requisito));
  }

  private static String mensaje(String funcion, String plan, String requisito) {
    if (plan == null) {
      return "La clínica no tiene un plan asignado para usar " + funcion;
    }
    if (requisito != null) {
      return "La función "
          + funcion
          + " requiere "
          + requisito
          + ", que no está incluida en el plan "
          + plan;
    }
    return "La función " + funcion + " no está incluida en el plan " + plan;
  }
}
