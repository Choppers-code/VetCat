package com.vetcat.notificaciones;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración de notificaciones.
 *
 * @param retencionDias días que se conserva un aviso en la bandeja (NOT-006); 90 por defecto
 */
@ConfigurationProperties("vetcat.notificaciones")
public record NotificacionesProperties(Integer retencionDias) {

  public NotificacionesProperties {
    if (retencionDias == null || retencionDias < 1) {
      retencionDias = 90;
    }
  }

  /** Retención de la bandeja como duración. */
  public Duration retencion() {
    return Duration.ofDays(retencionDias);
  }
}
