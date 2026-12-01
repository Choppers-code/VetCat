package com.vetcat.planes.service;

/** El alta supera un límite del plan; el mensaje nombra el límite y el plan (PLA-003, 422). */
public class LimiteDePlanException extends RuntimeException {

  public LimiteDePlanException(String recurso, int maximo, String plan, long uso) {
    super(
        "El plan " + plan + " permite " + maximo + " " + recurso + " y la clínica ya tiene " + uso);
  }
}
