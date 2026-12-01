package com.vetcat.catalogo.repository;

/** Un límite del plan: recurso y máximo permitido. */
public interface LimiteRow {

  String getRecurso();

  Integer getMaximo();
}
