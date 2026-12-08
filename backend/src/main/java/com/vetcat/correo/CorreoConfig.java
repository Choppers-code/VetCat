package com.vetcat.correo;

import java.nio.charset.StandardCharsets;
import java.util.Properties;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;

/**
 * Arma el cliente SMTP con la configuración de entorno (#529).
 *
 * <p>El bean existe siempre, incluso sin configuración: quien envía comprueba antes y falla
 * cerrado. Así la API arranca sin SMTP y el resto de funciones, como el código manual de
 * vinculación, siguen disponibles.
 */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(CorreoProperties.class)
public class CorreoConfig {

  @Bean
  JavaMailSender javaMailSender(CorreoProperties propiedades) {
    JavaMailSenderImpl enviador = new JavaMailSenderImpl();
    enviador.setHost(propiedades.host());
    enviador.setPort(propiedades.puerto());
    enviador.setDefaultEncoding(StandardCharsets.UTF_8.name());
    if (propiedades.autenticado()) {
      enviador.setUsername(propiedades.usuario());
      enviador.setPassword(propiedades.clave());
    }
    Properties correo = enviador.getJavaMailProperties();
    correo.put("mail.smtp.auth", String.valueOf(propiedades.autenticado()));
    // Sin tiempos límite, un SMTP colgado dejaría la invitación esperando para siempre.
    correo.put("mail.smtp.connectiontimeout", "3000");
    correo.put("mail.smtp.timeout", "5000");
    correo.put("mail.smtp.writetimeout", "5000");
    if (propiedades.seguridad() == CorreoProperties.Seguridad.STARTTLS) {
      correo.put("mail.smtp.starttls.enable", "true");
      // Si el servidor no ofrece STARTTLS, no se cae a texto plano.
      correo.put("mail.smtp.starttls.required", "true");
      // JavaMail no comprueba por defecto que el certificado sea del host.
      correo.put("mail.smtp.ssl.checkserveridentity", "true");
    } else if (propiedades.seguridad() == CorreoProperties.Seguridad.SSL) {
      correo.put("mail.smtp.ssl.enable", "true");
      correo.put("mail.smtp.ssl.checkserveridentity", "true");
    }
    return enviador;
  }
}
