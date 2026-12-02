package com.vetcat.planes;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración de la vigencia de los planes (PLA-006 y PLA-007).
 *
 * <p>La gracia es configuración, no una constante: se ajusta por entorno sin tocar la lógica.
 *
 * @param diasDeGracia días que la clínica sigue operando después del vencimiento; 3 por defecto
 * @param suspensionCron cuándo corre la suspensión automática; una vez al día por defecto
 */
@ConfigurationProperties("vetcat.planes")
public record PlanesProperties(Integer diasDeGracia, String suspensionCron) {

  public PlanesProperties {
    if (diasDeGracia == null || diasDeGracia < 0) {
      diasDeGracia = 3;
    }
    if (suspensionCron == null || suspensionCron.isBlank()) {
      suspensionCron = "0 30 3 * * *";
    }
  }
}
