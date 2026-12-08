package com.vetcat.correo.service;

import com.vetcat.correo.CorreoProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.mail.MailException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Service;

/**
 * Adaptador SMTP sobre Spring Boot Mail (#529).
 *
 * <p>Falla cerrado: sin configuración completa no intenta el envío, y si el SMTP falla traduce el
 * error a {@link CorreoNoDisponibleException}. No registra destinatarios, cuerpos ni secretos; el
 * mensaje de la causa tampoco se registra, porque JavaMail puede incluir direcciones en él.
 */
@Service
public class EnviadorDeCorreoSmtp implements EnviadorDeCorreo {

  private static final Logger LOG = LoggerFactory.getLogger(EnviadorDeCorreoSmtp.class);

  private final JavaMailSender smtp;
  private final CorreoProperties propiedades;

  public EnviadorDeCorreoSmtp(JavaMailSender smtp, CorreoProperties propiedades) {
    this.smtp = smtp;
    this.propiedades = propiedades;
  }

  @Override
  public void enviar(String destinatario, String asunto, String cuerpo) {
    if (!propiedades.configurado()) {
      LOG.warn("No se envía el correo: falta configuración SMTP");
      throw new CorreoNoDisponibleException();
    }
    SimpleMailMessage mensaje = new SimpleMailMessage();
    mensaje.setFrom(propiedades.desde());
    mensaje.setTo(destinatario);
    mensaje.setSubject(asunto);
    mensaje.setText(cuerpo);
    try {
      smtp.send(mensaje);
    } catch (MailException excepcion) {
      LOG.warn("No se pudo enviar el correo: {}", excepcion.getClass().getSimpleName());
      throw new CorreoNoDisponibleException(excepcion);
    }
  }
}
