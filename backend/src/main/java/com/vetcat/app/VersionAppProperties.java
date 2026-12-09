package com.vetcat.app;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración de la versión de la app móvil.
 *
 * @param versionMinima versión mínima aceptada (semver, la compara la app); 0.0.1 por defecto
 */
@ConfigurationProperties("vetcat.app")
public record VersionAppProperties(String versionMinima) {

  public VersionAppProperties {
    if (versionMinima == null || versionMinima.isBlank()) {
      versionMinima = "0.0.1";
    }
  }
}
