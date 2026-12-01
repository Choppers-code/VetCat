package com.vetcat.planes.service;

import java.util.Map;
import java.util.OptionalInt;
import java.util.Set;

/**
 * Plan de la clínica tal como lo lee la verificación (PLA-003 y PLA-004).
 *
 * <p>Se construye en cada petición desde el catálogo; no se guarda ni se cachea.
 */
public record PlanDeClinica(
    long id, String nombre, Set<String> funciones, Map<String, Integer> limites) {

  public PlanDeClinica {
    funciones = Set.copyOf(funciones);
    limites = Map.copyOf(limites);
  }

  public boolean incluye(String funcion) {
    return funciones.contains(funcion);
  }

  /** Vacío significa que el plan no limita ese recurso. */
  public OptionalInt limite(String recurso) {
    Integer maximo = limites.get(recurso);
    return maximo == null ? OptionalInt.empty() : OptionalInt.of(maximo);
  }
}
