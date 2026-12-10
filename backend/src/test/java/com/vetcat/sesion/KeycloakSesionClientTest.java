package com.vetcat.sesion;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import com.vetcat.sesion.dto.SesionResponse;
import com.vetcat.sesion.service.CredencialesInvalidasException;
import com.vetcat.sesion.service.CuentaNoActivadaException;
import com.vetcat.sesion.service.KeycloakNoDisponibleException;
import com.vetcat.sesion.service.KeycloakSesionClient;
import com.vetcat.sesion.service.SesionNoRenovableException;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;

/**
 * La traducción de Keycloak al sobre del proyecto: credenciales, cuenta pendiente, refresco
 * vencido, cliente mal configurado y cuerpo ilegible. Sin Spring ni Docker: un HTTP local.
 */
class KeycloakSesionClientTest {

  private static final ObjectMapper JSON = new ObjectMapper();
  private static final AtomicInteger LLAMADAS = new AtomicInteger();

  private static HttpServer servidor;
  private static String url;
  private static volatile int estado;
  private static volatile String cuerpo;

  @BeforeAll
  static void levantaKeycloak() throws IOException {
    servidor = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
    servidor.createContext(
        "/realms/vetcat/protocol/openid-connect/token",
        intercambio -> {
          LLAMADAS.incrementAndGet();
          byte[] bytes = cuerpo.getBytes(UTF_8);
          intercambio.getResponseHeaders().add("Content-Type", "application/json");
          intercambio.sendResponseHeaders(estado, bytes.length);
          try (OutputStream salida = intercambio.getResponseBody()) {
            salida.write(bytes);
          }
        });
    servidor.start();
    url = "http://127.0.0.1:" + servidor.getAddress().getPort();
  }

  @AfterAll
  static void apagaKeycloak() {
    servidor.stop(0);
  }

  @BeforeEach
  void reinicia() {
    estado = 200;
    cuerpo = token();
    LLAMADAS.set(0);
  }

  private static String token() {
    return "{\"access_token\":\"acceso\",\"refresh_token\":\"refresco\","
        + "\"id_token\":\"id\",\"expires_in\":300,\"refresh_expires_in\":1800,"
        + "\"token_type\":\"Bearer\"}";
  }

  private static KeycloakSesionClient cliente(String secreto) {
    return new KeycloakSesionClient(new BffProperties(url, "vetcat", "vetcat-bff", secreto), JSON);
  }

  @Test
  void sin_secreto_falla_cerrado_sin_llamar_a_keycloak() {
    assertThatThrownBy(() -> cliente("").iniciar("demo@vetcat.dev", "clave"))
        .isInstanceOf(KeycloakNoDisponibleException.class);
    assertThat(LLAMADAS.get()).isZero();
  }

  @Test
  void el_exito_devuelve_los_campos_del_token() {
    SesionResponse respuesta = cliente("secreto").iniciar("demo@vetcat.dev", "clave");

    assertThat(respuesta.acceso()).isEqualTo("acceso");
    assertThat(respuesta.refresco()).isEqualTo("refresco");
    assertThat(respuesta.idToken()).isEqualTo("id");
    assertThat(respuesta.segundosDeVida()).isEqualTo(300);
    assertThat(respuesta.segundosDeVidaDelRefresco()).isEqualTo(1800);
    assertThat(respuesta.tipo()).isEqualTo("Bearer");
  }

  @Test
  void una_contrasena_mala_es_credenciales_invalidas() {
    estado = 401;
    cuerpo = "{\"error\":\"invalid_grant\",\"error_description\":\"Invalid user credentials\"}";

    assertThatThrownBy(() -> cliente("secreto").iniciar("demo@vetcat.dev", "mala"))
        .isInstanceOf(CredencialesInvalidasException.class);
  }

  @Test
  void una_cuenta_con_acciones_pendientes_no_es_contrasena_mala() {
    estado = 401;
    cuerpo = "{\"error\":\"invalid_grant\",\"error_description\":\"Account is not fully set up\"}";

    assertThatThrownBy(() -> cliente("secreto").iniciar("pendiente@vetcat.dev", "buena"))
        .isInstanceOf(CuentaNoActivadaException.class);
  }

  @Test
  void un_cliente_mal_configurado_es_503_y_no_contrasena_mala() {
    estado = 401;
    cuerpo = "{\"error\":\"invalid_client\"}";

    assertThatThrownBy(() -> cliente("secreto").iniciar("demo@vetcat.dev", "clave"))
        .isInstanceOf(KeycloakNoDisponibleException.class);
  }

  @Test
  void un_cuerpo_ilegible_es_503() {
    estado = 400;
    cuerpo = "esto no es json";

    assertThatThrownBy(() -> cliente("secreto").iniciar("demo@vetcat.dev", "clave"))
        .isInstanceOf(KeycloakNoDisponibleException.class);
  }

  @Test
  void renovar_con_un_refresco_vencido_pide_volver_a_entrar() {
    estado = 400;
    cuerpo = "{\"error\":\"invalid_grant\"}";

    assertThatThrownBy(() -> cliente("secreto").renovar("vencido"))
        .isInstanceOf(SesionNoRenovableException.class);
  }
}
