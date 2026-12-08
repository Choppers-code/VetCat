package com.vetcat.notificaciones.service;

/**
 * Detalle operativo de un aviso para la bandeja (NOT-001, NOT-002 y NOT-004).
 *
 * <p>Solo se guarda en la bandeja. El push (#503) debe usar {@link EventoAviso#textoPush()},
 * general y sin nombres, fechas, motivos ni datos clínicos (NOT-008/FR-005), nunca este detalle.
 */
public record DetalleAviso(
    String mascota, String fecha, String estado, String horario, String resultado, String motivo) {

  /** Máximo de la columna {@code notificacion.texto}: el detalle se recorta, no rompe el aviso. */
  private static final int MAXIMO = 500;

  /** Añade al texto base solo los datos presentes, cada uno con su etiqueta. */
  public String completar(String base) {
    StringBuilder texto = new StringBuilder(base);
    if (mascota != null) {
      texto.append(" Mascota: ").append(mascota).append('.');
    }
    if (fecha != null) {
      texto.append(" Fecha de la cita: ").append(fecha).append('.');
    }
    if (estado != null) {
      texto.append(" Estado: ").append(estado).append('.');
    }
    if (horario != null) {
      texto.append(" Horario nuevo: ").append(horario).append('.');
    }
    if (resultado != null) {
      texto.append(" Resultado: ").append(resultado).append('.');
    }
    if (motivo != null) {
      texto.append(" Motivo: ").append(motivo).append('.');
    }
    return texto.length() > MAXIMO ? texto.substring(0, MAXIMO) : texto.toString();
  }
}
