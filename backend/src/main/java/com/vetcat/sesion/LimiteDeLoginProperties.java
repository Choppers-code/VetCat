package com.vetcat.sesion;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Límite de intentos de login por IP y ventana fija.
 *
 * @param maximo intentos permitidos en cada ventana; 10 por defecto
 * @param ventana duración de la ventana; 1 minuto por defecto
 */
@ConfigurationProperties("vetcat.limite.login")
public record LimiteDeLoginProperties(Integer maximo, Duration ventana) {

  public LimiteDeLoginProperties {
    if (maximo == null) {
      maximo = 10;
    }
    if (ventana == null) {
      ventana = Duration.ofMinutes(1);
    }
    if (maximo < 1) {
      throw new IllegalArgumentException("VETCAT_LIMITE_LOGIN_MAXIMO debe ser 1 o más");
    }
    if (ventana.toMillis() < 1000) {
      throw new IllegalArgumentException(
          "VETCAT_LIMITE_LOGIN_VENTANA debe durar al menos 1 segundo");
    }
  }
}
