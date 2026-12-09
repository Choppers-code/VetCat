package com.vetcat.security;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Límite de peticiones de la búsqueda, por usuario y clínica.
 *
 * @param maximo peticiones permitidas en cada ventana; 120 por defecto
 * @param ventana duración de la ventana fija; 1 minuto por defecto
 */
@ConfigurationProperties("vetcat.limite.busqueda")
public record LimiteDeTasaProperties(Integer maximo, Duration ventana) {

  public LimiteDeTasaProperties {
    if (maximo == null || maximo < 1) {
      maximo = 120;
    }
    if (ventana == null || ventana.toMillis() < 1000) {
      ventana = Duration.ofMinutes(1);
    }
  }
}
