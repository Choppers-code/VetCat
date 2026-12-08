package com.vetcat.plataforma.entity;

/** Acciones de plataforma que se auditan; la lista cerrada vive también en el CHECK de la tabla. */
public enum AccionDePlataforma {
  ALTA_CLINICA,
  EDICION_CLINICA,
  CAMBIO_PLAN,
  CAMBIO_ESTADO_CLINICA,
  ALTA_PLAN,
  CAMBIO_PLAN_CATALOGO,
  PAGO_REGISTRADO
}
