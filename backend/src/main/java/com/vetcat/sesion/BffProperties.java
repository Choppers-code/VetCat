package com.vetcat.sesion;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Cliente confidencial con el que la API canjea credenciales en Keycloak (ADR-0013).
 *
 * <p>La URL es la de Keycloak, que en el compose es la interna ({@code keycloak:8080}) mientras el
 * emisor del token sigue siendo el público: Keycloak se configura con su hostname público. El
 * secreto llega por entorno y nunca se escribe en el repositorio; si falta, el login falla cerrado
 * con 503.
 *
 * @param url URL base de Keycloak, sin la ruta del realm
 * @param realm realm donde vive el cliente
 * @param cliente id del cliente confidencial
 * @param secreto secreto del cliente; vacío hasta configurarlo
 */
@ConfigurationProperties("vetcat.bff")
public record BffProperties(String url, String realm, String cliente, String secreto) {

  public BffProperties {
    if (url == null || url.isBlank()) {
      url = "http://localhost:8080";
    }
    url = url.strip().replaceAll("/+$", "");
    if (realm == null || realm.isBlank()) {
      realm = "vetcat";
    }
    if (cliente == null || cliente.isBlank()) {
      cliente = "vetcat-bff";
    }
    // El secreto puede faltar: el cliente responde 503 al primer intento de login.
  }
}
