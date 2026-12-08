package com.vetcat.correo;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración del correo saliente de la API (invitaciones al portal, #529).
 *
 * <p>Todo llega por variables de entorno ({@code VETCAT_SMTP_*}); nada de esto vive en el
 * repositorio. Una configuración incompleta no impide arrancar: el envío falla cerrado y el código
 * de vinculación manual (IDA-008) sigue funcionando.
 *
 * @param host servidor SMTP
 * @param puerto puerto SMTP; si falta, el habitual de la seguridad elegida
 * @param usuario usuario del SMTP; opcional en servidores sin autenticación
 * @param clave contraseña del SMTP; solo existe si hay usuario
 * @param desde remitente de las invitaciones
 * @param seguridad cómo se protege la conexión: STARTTLS, SSL o NINGUNA
 */
@ConfigurationProperties("vetcat.correo")
public record CorreoProperties(
    String host, Integer puerto, String usuario, String clave, String desde, Seguridad seguridad) {

  /** Protección de la conexión con el servidor SMTP. */
  public enum Seguridad {
    STARTTLS,
    SSL,
    NINGUNA
  }

  public CorreoProperties {
    host = texto(host);
    usuario = texto(usuario);
    clave = texto(clave);
    desde = texto(desde);
    seguridad = seguridad == null ? Seguridad.STARTTLS : seguridad;
    if (puerto == null || puerto < 1) {
      puerto = puertoPorDefecto(seguridad);
    }
  }

  /**
   * Si la configuración alcanza para intentar un envío. Usuario y contraseña van juntos o no van:
   * medio par de credenciales es un error de configuración, no un servidor sin autenticación.
   */
  public boolean configurado() {
    return host != null && desde != null && (usuario == null) == (clave == null);
  }

  /** Si el servidor exige usuario y contraseña. */
  public boolean autenticado() {
    return usuario != null;
  }

  private static int puertoPorDefecto(Seguridad seguridad) {
    return switch (seguridad) {
      case SSL -> 465;
      case STARTTLS -> 587;
      case NINGUNA -> 25;
    };
  }

  private static String texto(String valor) {
    return valor == null || valor.isBlank() ? null : valor;
  }
}
