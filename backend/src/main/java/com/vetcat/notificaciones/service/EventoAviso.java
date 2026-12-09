package com.vetcat.notificaciones.service;

/**
 * Eventos de dominio que generan un aviso (NOT-001 a NOT-004 y NOT-007).
 *
 * <p>El texto de la bandeja lleva el detalle que piden los requisitos; el de push es siempre
 * general: sin nombres, fechas, motivos ni datos clínicos (NOT-008/FR-005).
 */
public enum EventoAviso {
  CITA_REGISTRADA("CITA", "Cita registrada", "Se registró una cita en tu cuenta."),
  CITA_SOLICITADA("CITA", "Cita por confirmar", "Tienes una cita por confirmar."),
  CITA_CONFIRMADA("CITA", "Cita confirmada", "Tu cita fue confirmada."),
  CITA_REPROGRAMADA("CITA", "Cita reprogramada", "Tu cita cambió de horario."),
  CITA_CANCELADA("CITA", "Cita cancelada", "Tu cita fue cancelada."),
  CITA_CANCELADA_POR_BLOQUEO(
      "CITA", "Cita cancelada", "Tu cita fue cancelada por un bloqueo de la agenda."),
  SOLICITUD_PENDIENTE(
      "SOLICITUD", "Solicitud por revisar", "Tienes una solicitud de cancelación por revisar."),
  SOLICITUD_RESUELTA(
      "SOLICITUD", "Solicitud resuelta", "Tu solicitud de cancelación fue resuelta."),
  VACUNA_PROXIMA_DOSIS(
      "VACUNA",
      "Recordatorio de vacuna",
      "Tu mascota tiene una próxima dosis de vacuna pendiente.");

  private final String tipo;
  private final String titulo;
  private final String texto;

  EventoAviso(String tipo, String titulo, String texto) {
    this.tipo = tipo;
    this.titulo = titulo;
    this.texto = texto;
  }

  public String tipo() {
    return tipo;
  }

  public String titulo() {
    return titulo;
  }

  /** Texto de bandeja: el general más el detalle del evento, si lo hay. */
  public String texto(DetalleAviso detalle) {
    return detalle == null ? texto : detalle.completar(texto);
  }

  /** Texto general para el push (#503), sin el detalle de la bandeja (FR-005). */
  public String textoPush() {
    return texto;
  }

  /**
   * Clave estable del aviso: el evento y su referencia. Un reintento o un evento duplicado
   * reutiliza la misma clave y la base de datos descarta la segunda fila (NOT-007).
   */
  public String clave(long referenciaId) {
    return name() + ":" + referenciaId;
  }
}
