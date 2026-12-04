package com.vetcat.reportes.service;

/** El rango del reporte falta, está invertido o pasa del máximo (REP-001, 422). */
public class RangoDeReporteInvalidoException extends RuntimeException {

  public RangoDeReporteInvalidoException(String mensaje) {
    super(mensaje);
  }
}
