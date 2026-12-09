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
    if (maximo == null) {
      maximo = 120;
    }
    if (ventana == null) {
      ventana = Duration.ofMinutes(1);
    }
    if (maximo < 1) {
      throw new IllegalArgumentException("VETCAT_LIMITE_BUSQUEDA_MAXIMO debe ser 1 o más");
    }
    if (ventana.toMillis() < 1000) {
      throw new IllegalArgumentException(
          "VETCAT_LIMITE_BUSQUEDA_VENTANA debe durar al menos 1 segundo");
    }
  }
}
