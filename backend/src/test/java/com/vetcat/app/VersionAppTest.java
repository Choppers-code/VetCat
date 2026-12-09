package com.vetcat.app;

import static org.assertj.core.api.Assertions.assertThat;

import com.vetcat.app.service.VersionAppService;
import org.junit.jupiter.api.Test;

/** La versión mínima sale de la configuración y tiene un valor seguro si falta. */
class VersionAppTest {

  @Test
  void publica_la_version_configurada() {
    VersionAppService servicio = new VersionAppService(new VersionAppProperties("1.4.0"));

    assertThat(servicio.version().versionMinima()).isEqualTo("1.4.0");
  }

  @Test
  void sin_configuracion_usa_la_version_mas_baja() {
    assertThat(new VersionAppProperties(null).versionMinima()).isEqualTo("0.0.1");
    assertThat(new VersionAppProperties(" ").versionMinima()).isEqualTo("0.0.1");
  }
}
