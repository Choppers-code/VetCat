package com.vetcat.notificaciones.dto;

import java.time.Instant;
import java.util.List;

/** Respuestas de la bandeja de avisos (NOT-005). */
public final class NotificacionDtos {

  private NotificacionDtos() {}

  /** Aviso de la bandeja: texto general y referencia interna al elemento. */
  public record NotificacionResponse(
      long id,
      String tipo,
      String titulo,
      String texto,
      String referenciaTipo,
      Long referenciaId,
      boolean leida,
      Instant creadaEn) {}

  /** Bandeja reciente del usuario, con el total de no leídas. */
  public record BandejaResponse(List<NotificacionResponse> notificaciones, long noLeidas) {}

  /** Contador de avisos sin leer. */
  public record ContadorResponse(long noLeidas) {}
}
