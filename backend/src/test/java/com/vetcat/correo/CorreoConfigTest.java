package com.vetcat.correo;

import static org.assertj.core.api.Assertions.assertThat;

import com.vetcat.correo.CorreoProperties.Seguridad;
import org.junit.jupiter.api.Test;
import org.springframework.mail.javamail.JavaMailSenderImpl;

class CorreoConfigTest {

  @Test
  void verifica_el_certificado_y_exige_tls_cuando_lo_hay() {
    assertThat(enviador(Seguridad.STARTTLS).getJavaMailProperties())
        .containsEntry("mail.smtp.starttls.required", "true")
        .containsEntry("mail.smtp.ssl.checkserveridentity", "true");
    assertThat(enviador(Seguridad.SSL).getJavaMailProperties())
        .containsEntry("mail.smtp.ssl.checkserveridentity", "true");
    assertThat(enviador(Seguridad.NINGUNA).getJavaMailProperties())
        .doesNotContainKey("mail.smtp.ssl.checkserveridentity");
  }

  private static JavaMailSenderImpl enviador(Seguridad seguridad) {
    return (JavaMailSenderImpl)
        new CorreoConfig()
            .javaMailSender(
                new CorreoProperties(
                    "smtp.ejemplo.test", 587, null, null, "no-reply@vetcat.dev", seguridad));
  }
}
