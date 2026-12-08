package com.vetcat.correo;

import static org.assertj.core.api.Assertions.assertThat;

import com.vetcat.correo.CorreoProperties.Seguridad;
import org.junit.jupiter.api.Test;

class CorreoPropertiesTest {

  @Test
  void usa_el_puerto_por_defecto_de_cada_seguridad() {
    assertThat(propiedades(null, Seguridad.STARTTLS).puerto()).isEqualTo(587);
    assertThat(propiedades(null, Seguridad.SSL).puerto()).isEqualTo(465);
    assertThat(propiedades(null, Seguridad.NINGUNA).puerto()).isEqualTo(25);
  }

  @Test
  void sin_host_o_sin_remitente_no_esta_configurado() {
    assertThat(
            new CorreoProperties(null, null, null, null, "no-reply@vetcat.dev", null).configurado())
        .isFalse();
    assertThat(
            new CorreoProperties("smtp.ejemplo.test", null, null, null, null, null).configurado())
        .isFalse();
  }

  @Test
  void usuario_y_clave_van_juntos() {
    assertThat(
            new CorreoProperties(
                    "smtp.ejemplo.test", null, "usuario", null, "no-reply@vetcat.dev", null)
                .configurado())
        .isFalse();
    assertThat(
            new CorreoProperties(
                    "smtp.ejemplo.test", null, null, "clave", "no-reply@vetcat.dev", null)
                .configurado())
        .isFalse();
    assertThat(
            new CorreoProperties(
                    "smtp.ejemplo.test", null, "usuario", "clave", "no-reply@vetcat.dev", null)
                .configurado())
        .isTrue();
  }

  private static CorreoProperties propiedades(Integer puerto, Seguridad seguridad) {
    return new CorreoProperties(
        "smtp.ejemplo.test", puerto, null, null, "no-reply@vetcat.dev", seguridad);
  }
}
