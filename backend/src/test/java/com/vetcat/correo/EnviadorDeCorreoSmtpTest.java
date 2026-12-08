package com.vetcat.correo;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import com.vetcat.correo.CorreoProperties.Seguridad;
import com.vetcat.correo.service.CorreoNoDisponibleException;
import com.vetcat.correo.service.EnviadorDeCorreoSmtp;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.mail.MailSendException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;

@ExtendWith(OutputCaptureExtension.class)
class EnviadorDeCorreoSmtpTest {

  private static final String DESTINATARIO = "cliente@ejemplo.test";
  private static final String ASUNTO = "Invitación al portal";
  private static final String CUERPO = "Abre este enlace para entrar: https://vetcat.test/i/abc";
  private static final String CLAVE = "clave-secreta-del-smtp";

  @Test
  void envia_destinatario_asunto_y_cuerpo() {
    JavaMailSender smtp = mock(JavaMailSender.class);
    EnviadorDeCorreoSmtp enviador = new EnviadorDeCorreoSmtp(smtp, configurado());

    enviador.enviar(DESTINATARIO, ASUNTO, CUERPO);

    ArgumentCaptor<SimpleMailMessage> mensaje = ArgumentCaptor.forClass(SimpleMailMessage.class);
    verify(smtp).send(mensaje.capture());
    assertThat(mensaje.getValue().getFrom()).isEqualTo("no-reply@vetcat.dev");
    assertThat(mensaje.getValue().getTo()).containsExactly(DESTINATARIO);
    assertThat(mensaje.getValue().getSubject()).isEqualTo(ASUNTO);
    assertThat(mensaje.getValue().getText()).isEqualTo(CUERPO);
  }

  @Test
  void un_fallo_de_smtp_lanza_la_excepcion_de_correo_no_disponible() {
    JavaMailSender smtp = mock(JavaMailSender.class);
    doThrow(new MailSendException("conexión rechazada"))
        .when(smtp)
        .send(any(SimpleMailMessage.class));
    EnviadorDeCorreoSmtp enviador = new EnviadorDeCorreoSmtp(smtp, configurado());

    assertThatThrownBy(() -> enviador.enviar(DESTINATARIO, ASUNTO, CUERPO))
        .isInstanceOf(CorreoNoDisponibleException.class)
        .hasMessageContaining("no está disponible");
  }

  @Test
  void sin_configuracion_falla_cerrado_sin_tocar_el_smtp() {
    JavaMailSender smtp = mock(JavaMailSender.class);
    EnviadorDeCorreoSmtp enviador =
        new EnviadorDeCorreoSmtp(
            smtp, new CorreoProperties(null, null, null, null, null, Seguridad.STARTTLS));

    assertThatThrownBy(() -> enviador.enviar(DESTINATARIO, ASUNTO, CUERPO))
        .isInstanceOf(CorreoNoDisponibleException.class);
    verifyNoInteractions(smtp);
  }

  @Test
  void no_registra_destinatario_cuerpo_ni_secretos(CapturedOutput salida) {
    JavaMailSender smtp = mock(JavaMailSender.class);
    doThrow(new MailSendException("rechazado: " + DESTINATARIO))
        .when(smtp)
        .send(any(SimpleMailMessage.class));
    EnviadorDeCorreoSmtp enviador = new EnviadorDeCorreoSmtp(smtp, configurado());

    assertThatThrownBy(() -> enviador.enviar(DESTINATARIO, ASUNTO, CUERPO))
        .isInstanceOf(CorreoNoDisponibleException.class);

    assertThat(salida).doesNotContain(DESTINATARIO).doesNotContain(CUERPO).doesNotContain(CLAVE);
  }

  private static CorreoProperties configurado() {
    return new CorreoProperties(
        "smtp.ejemplo.test", 587, "usuario", CLAVE, "no-reply@vetcat.dev", Seguridad.STARTTLS);
  }
}
