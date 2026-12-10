package com.vetcat.sesion.service;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.vetcat.sesion.BffProperties;
import com.vetcat.sesion.dto.SesionResponse;
import java.net.http.HttpClient;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;
import tools.jackson.databind.ObjectMapper;

/**
 * Habla con el endpoint de tokens de Keycloak en nombre del cliente (ADR-0013).
 *
 * <p>Usa el cliente confidencial {@code vetcat-bff}: la persona nunca ve Keycloak ni su secreto.
 * Nunca se registran contraseñas, tokens ni cuerpos de respuesta; solo el estado o el código de
 * error.
 */
@Component
public class KeycloakSesionClient {

  private static final Logger LOG = LoggerFactory.getLogger(KeycloakSesionClient.class);
  private static final String TOKEN = "/realms/{realm}/protocol/openid-connect/token";
  private static final String CIERRE = "/realms/{realm}/protocol/openid-connect/logout";

  private final BffProperties propiedades;
  private final ObjectMapper json;
  private final RestClient http;

  public KeycloakSesionClient(BffProperties propiedades, ObjectMapper json) {
    this.propiedades = propiedades;
    this.json = json;
    this.http =
        RestClient.builder()
            .baseUrl(propiedades.url())
            .requestFactory(fabricaConTiemposLimite())
            .build();
  }

  /** Sin tiempos límite, un Keycloak colgado dejaría el login esperando para siempre. */
  private static JdkClientHttpRequestFactory fabricaConTiemposLimite() {
    HttpClient cliente = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
    JdkClientHttpRequestFactory fabrica = new JdkClientHttpRequestFactory(cliente);
    fabrica.setReadTimeout(Duration.ofSeconds(10));
    return fabrica;
  }

  /**
   * Canjea correo y contraseña con direct access grant.
   *
   * @throws CredencialesInvalidasException si Keycloak las rechaza
   * @throws KeycloakNoDisponibleException si no responde o el cliente está mal configurado
   */
  public SesionResponse iniciar(String correo, String contrasena) {
    MultiValueMap<String, String> formulario = formulario("password");
    formulario.add("username", correo);
    formulario.add("password", contrasena);
    formulario.add("scope", "openid");
    return canjear(formulario, true);
  }

  /**
   * Renueva la sesión con el token de refresco.
   *
   * @throws SesionNoRenovableException si el refresco venció o fue revocado
   * @throws KeycloakNoDisponibleException si no responde o el cliente está mal configurado
   */
  public SesionResponse renovar(String refresco) {
    MultiValueMap<String, String> formulario = formulario("refresh_token");
    formulario.add("refresh_token", refresco);
    return canjear(formulario, false);
  }

  /**
   * Revoca la sesión en Keycloak. Es idempotente: un refresco ya vencido o revocado no es un error,
   * porque el resultado buscado ya se cumplió.
   *
   * @throws KeycloakNoDisponibleException si Keycloak no responde
   */
  public void cerrar(String refresco) {
    MultiValueMap<String, String> formulario = formulario("refresh_token");
    formulario.add("refresh_token", refresco);
    try {
      http.post()
          .uri(CIERRE, propiedades.realm())
          .contentType(MediaType.APPLICATION_FORM_URLENCODED)
          .body(formulario)
          .retrieve()
          .toBodilessEntity();
    } catch (RestClientResponseException excepcion) {
      int estado = excepcion.getStatusCode().value();
      if (estado == 400 || estado == 401 || estado == 404) {
        return;
      }
      LOG.warn("Keycloak respondió {} al cerrar la sesión", estado);
      throw new KeycloakNoDisponibleException(excepcion);
    } catch (ResourceAccessException excepcion) {
      LOG.warn("No se pudo alcanzar Keycloak al cerrar la sesión: {}", tipo(excepcion));
      throw new KeycloakNoDisponibleException(excepcion);
    }
  }

  private MultiValueMap<String, String> formulario(String concesion) {
    if (propiedades.secreto() == null || propiedades.secreto().isBlank()) {
      LOG.warn("Falta VETCAT_BFF_CLIENTE_SECRETO: el login responde 503");
      throw new KeycloakNoDisponibleException("Falta el secreto del cliente BFF");
    }
    MultiValueMap<String, String> formulario = new LinkedMultiValueMap<>();
    formulario.add("grant_type", concesion);
    formulario.add("client_id", propiedades.cliente());
    formulario.add("client_secret", propiedades.secreto());
    return formulario;
  }

  private SesionResponse canjear(MultiValueMap<String, String> formulario, boolean esLogin) {
    try {
      RespuestaToken respuesta =
          http.post()
              .uri(TOKEN, propiedades.realm())
              .contentType(MediaType.APPLICATION_FORM_URLENCODED)
              .body(formulario)
              .retrieve()
              .body(RespuestaToken.class);
      if (respuesta == null || sinTexto(respuesta.accessToken())) {
        LOG.warn("Keycloak respondió sin access_token al canjear la sesión");
        throw new KeycloakNoDisponibleException("Respuesta sin token");
      }
      return new SesionResponse(
          respuesta.accessToken(),
          texto(respuesta.refreshToken()),
          texto(respuesta.idToken()),
          segundos(respuesta.expiresIn()),
          segundos(respuesta.refreshExpiresIn()),
          texto(respuesta.tokenType(), "Bearer"));
    } catch (RestClientResponseException excepcion) {
      throw traducir(excepcion, esLogin);
    } catch (ResourceAccessException excepcion) {
      LOG.warn("No se pudo alcanzar Keycloak para la sesión: {}", tipo(excepcion));
      throw new KeycloakNoDisponibleException(excepcion);
    } catch (RestClientException excepcion) {
      // Respuesta ilegible (JSON roto, tipo inesperado): no es un fallo de la persona.
      LOG.warn("Respuesta ilegible de Keycloak al canjear la sesión: {}", tipo(excepcion));
      throw new KeycloakNoDisponibleException(excepcion);
    }
  }

  /**
   * Un {@code invalid_grant} es la persona (credenciales, cuenta pendiente o refresco vencido);
   * cualquier otro rechazo es configuración o indisponibilidad y no se disfraza de contraseña mala.
   */
  private RuntimeException traducir(RestClientResponseException excepcion, boolean esLogin) {
    int estado = excepcion.getStatusCode().value();
    RespuestaError error = errorDelCuerpo(excepcion.getResponseBodyAsString());
    if ("invalid_grant".equals(error.codigo())) {
      // Keycloak solo responde esto con la contraseña correcta y acciones pendientes.
      if (esLogin && esCuentaPendiente(error.descripcion())) {
        return new CuentaNoActivadaException();
      }
      return esLogin ? new CredencialesInvalidasException() : new SesionNoRenovableException();
    }
    LOG.warn("Keycloak respondió {} ({}) al canjear la sesión", estado, error.codigo());
    return new KeycloakNoDisponibleException(excepcion);
  }

  private static boolean esCuentaPendiente(String descripcion) {
    return descripcion != null
        && descripcion.toLowerCase(java.util.Locale.ROOT).contains("account is not fully set up");
  }

  private RespuestaError errorDelCuerpo(String cuerpo) {
    if (cuerpo == null || cuerpo.isBlank()) {
      return new RespuestaError("sin cuerpo", null);
    }
    try {
      RespuestaError respuesta = json.readValue(cuerpo, RespuestaError.class);
      return new RespuestaError(
          respuesta.codigo() == null ? "sin código" : respuesta.codigo(), respuesta.descripcion());
    } catch (RuntimeException excepcion) {
      return new RespuestaError("cuerpo ilegible", null);
    }
  }

  private static String tipo(Exception excepcion) {
    return excepcion.getClass().getSimpleName();
  }

  private static long segundos(Long valor) {
    return valor == null || valor < 0 ? 0 : valor;
  }

  private static boolean sinTexto(String valor) {
    return valor == null || valor.isBlank();
  }

  private static String texto(String valor) {
    return texto(valor, "");
  }

  private static String texto(String valor, String porDefecto) {
    return sinTexto(valor) ? porDefecto : valor;
  }

  @JsonIgnoreProperties(ignoreUnknown = true)
  private record RespuestaToken(
      @JsonProperty("access_token") String accessToken,
      @JsonProperty("refresh_token") String refreshToken,
      @JsonProperty("id_token") String idToken,
      @JsonProperty("expires_in") Long expiresIn,
      @JsonProperty("refresh_expires_in") Long refreshExpiresIn,
      @JsonProperty("token_type") String tokenType) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  private record RespuestaError(
      @JsonProperty("error") String codigo,
      @JsonProperty("error_description") String descripcion) {}
}
