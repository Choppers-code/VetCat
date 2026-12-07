package com.vetcat.vacunas;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración de vacunas.
 *
 * @param diasAlerta días hacia delante que entran en la lista de alertas (VAC-007); 30 por defecto
 */
@ConfigurationProperties("vetcat.vacunas")
public record VacunasProperties(Integer diasAlerta) {

  public VacunasProperties {
    if (diasAlerta == null || diasAlerta < 0) {
      diasAlerta = 30;
    }
  }
}
