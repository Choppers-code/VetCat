package com.vetcat.plataforma;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Credenciales de la Admin API de Keycloak (CLI-002).
 *
 * <p>Nada de esto vive en el repositorio: la URL, el realm y las credenciales llegan por variables
 * de entorno. Si faltan, el alta falla cerrada con 503 en vez de arrancar mal.
 *
 * @param url URL base de Keycloak, sin la ruta del realm
 * @param realm realm donde se crean los administradores de clínica
 * @param admin credenciales para la Admin API
 */
@ConfigurationProperties("vetcat.keycloak")
public record KeycloakAdminProperties(String url, String realm, Admin admin) {

  public KeycloakAdminProperties {
    if (url == null || url.isBlank()) {
      url = "http://localhost:8080";
    }
    url = url.strip().replaceAll("/+$", "");
    if (realm == null || realm.isBlank()) {
      realm = "vetcat";
    }
    if (admin == null) {
      admin = new Admin(null, null, null, null);
    }
  }

  /**
   * Credenciales de la Admin API.
   *
   * <p>Con secreto se usa la cuenta de servicio de un cliente confidencial del realm (flujo
   * client_credentials); sin él, el usuario administrador del realm maestro (flujo password), que
   * es como lo hacen los scripts locales.
   *
   * @param cliente id del cliente de Keycloak
   * @param secreto secreto del cliente; opcional
   * @param usuario usuario administrador; solo se usa sin secreto
   * @param clave contraseña del administrador; solo se usa sin secreto
   */
  public record Admin(String cliente, String secreto, String usuario, String clave) {

    public Admin {
      if (cliente == null || cliente.isBlank()) {
        cliente = "admin-cli";
      }
      // El resto puede faltar: el adaptador responde 503 cuando Keycloak rechaza el token.
    }
  }
}
