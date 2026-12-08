package com.vetcat.correo.service;

/** Envía un correo de texto plano. Hoy solo lo usa la invitación al portal (#315). */
public interface EnviadorDeCorreo {

  /**
   * Envía un correo.
   *
   * @throws CorreoNoDisponibleException si falta configuración o el servidor SMTP falla; el
   *     endpoint que lo use debe responder 503
   */
  void enviar(String destinatario, String asunto, String cuerpo);
}
