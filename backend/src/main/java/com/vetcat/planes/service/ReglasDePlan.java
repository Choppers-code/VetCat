package com.vetcat.planes.service;

import java.util.Map;
import java.util.Set;

/** Lista cerrada de funciones, requisitos y recursos de plan (PLA-001 y PLA-004). */
public final class ReglasDePlan {

  public static final Set<String> FUNCIONES =
      Set.of(
          "portal_cliente",
          "recordatorios",
          "ventas",
          "turno_caja",
          "inventario",
          "visitas_domicilio",
          "reportes");

  /** Funciones que dejan de estar disponibles si falta su requisito. */
  public static final Map<String, Set<String>> REQUISITOS =
      Map.of("turno_caja", Set.of("ventas"), "inventario", Set.of("ventas"));

  public static final Set<String> RECURSOS = Set.of("usuarios", "veterinarios", "mascotas");

  private ReglasDePlan() {}
}
