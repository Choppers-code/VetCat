package com.vetcat.sesion;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * El BFF de login de punta a punta (ADR-0013): endpoints públicos, canje en el Keycloak falso, 401
 * uniforme, renovación, cierre y límite de intentos.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      // Bajo a propósito: cada prueba usa su propia IP y la del límite hace 3 intentos.
      "vetcat.limite.login.maximo=2",
      // En MockMvc el filtro de reenvío hace lo mismo que el valve de Tomcat en nube:
      // la IP real sale de X-Forwarded-For.
      "server.forward-headers-strategy=framework"
    })
@AutoConfigureMockMvc
class SesionBffHttpTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final KeycloakFalso KEYCLOAK = iniciarKeycloak();

  private static KeycloakFalso iniciarKeycloak() {
    try {
      return KeycloakFalso.iniciar();
    } catch (Exception excepcion) {
      throw new IllegalStateException("No se pudo levantar el Keycloak falso", excepcion);
    }
  }

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
    registro.add("vetcat.bff.url", KEYCLOAK::url);
    registro.add("vetcat.bff.realm", () -> "vetcat");
    registro.add("vetcat.bff.cliente", () -> "vetcat-bff");
    registro.add("vetcat.bff.secreto", () -> KeycloakFalso.SECRETO);
  }

  @BeforeAll
  static void migraElCatalogo() throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute("CREATE SCHEMA catalogo");
    }
    Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();
  }

  @AfterAll
  static void detieneElKeycloak() {
    KEYCLOAK.detener();
  }

  @Autowired MockMvc mockMvc;

  /** Cada prueba usa una IP distinta para no compartir la ventana del límite. */
  private static String ip(int n) {
    return "192.0.2." + n;
  }

  private static String credenciales(String correo, String contrasena) {
    return "{\"correo\":\"" + correo + "\",\"contrasena\":\"" + contrasena + "\"}";
  }

  private MockHttpServletRequestBuilder login(String cuerpo, String ip) {
    return post("/api/v1/sesion")
        .contentType(APPLICATION_JSON)
        .content(cuerpo)
        .with(
            peticion -> {
              peticion.setRemoteAddr(ip);
              return peticion;
            });
  }

  private MockHttpServletRequestBuilder loginBueno(String ip) {
    return login(credenciales(KeycloakFalso.USUARIO, KeycloakFalso.CLAVE), ip);
  }

  private String cuerpoDe(MockHttpServletRequestBuilder peticion, int estado) throws Exception {
    return mockMvc
        .perform(peticion)
        .andExpect(status().is(estado))
        .andReturn()
        .getResponse()
        .getContentAsString(UTF_8);
  }

  @Test
  void el_login_es_publico_y_devuelve_los_tokens() throws Exception {
    mockMvc
        .perform(loginBueno(ip(1)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.acceso").isNotEmpty())
        .andExpect(jsonPath("$.data.refresco").isNotEmpty())
        .andExpect(jsonPath("$.data.idToken").isNotEmpty())
        .andExpect(jsonPath("$.data.segundosDeVida").value(300))
        .andExpect(jsonPath("$.data.segundosDeVidaDelRefresco").value(1800))
        .andExpect(jsonPath("$.data.tipo").value("Bearer"));

    var peticion = KEYCLOAK.ultima("/token");
    assertThat(peticion)
        .containsEntry("grant_type", "password")
        .containsEntry("client_id", "vetcat-bff")
        .containsEntry("client_secret", KeycloakFalso.SECRETO)
        .containsEntry("username", KeycloakFalso.USUARIO);
  }

  @Test
  void credenciales_malas_no_revelan_si_el_correo_existe() throws Exception {
    String contrasenaMala =
        cuerpoDe(login(credenciales(KeycloakFalso.USUARIO, "otra"), ip(2)), 401);
    String correoInexistente =
        cuerpoDe(login(credenciales("nadie@vetcat.dev", "otra"), ip(2)), 401);

    String mensaje = JsonPath.read(contrasenaMala, "$.message");
    String mensajeInexistente = JsonPath.read(correoInexistente, "$.message");
    assertThat(mensajeInexistente).isEqualTo(mensaje);
    assertThat(mensaje).isEqualTo("Correo o contraseña incorrectos");
    assertThat(contrasenaMala)
        .doesNotContain(KeycloakFalso.USUARIO)
        .doesNotContain("invalid_grant");
    assertThat(correoInexistente).doesNotContain("nadie@vetcat.dev");
  }

  @Test
  void una_cuenta_pendiente_responde_403_con_mensaje_de_activacion() throws Exception {
    String cuerpo =
        cuerpoDe(login(credenciales("pendiente@vetcat.dev", KeycloakFalso.CLAVE), ip(3)), 403);

    String mensaje = JsonPath.read(cuerpo, "$.message");
    assertThat(mensaje).contains("activada");
    assertThat(cuerpo).doesNotContain("pendiente@vetcat.dev");
  }

  @Test
  void renovar_devuelve_tokens_nuevos() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/sesion/renovar")
                .contentType(APPLICATION_JSON)
                .content("{\"refresco\":\"refresco-bueno-1\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.acceso").isNotEmpty())
        .andExpect(jsonPath("$.data.refresco").isNotEmpty());

    assertThat(KEYCLOAK.ultima("/token")).containsEntry("grant_type", "refresh_token");
  }

  @Test
  void renovar_con_refresco_vencido_responde_401() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/sesion/renovar")
                .contentType(APPLICATION_JSON)
                .content("{\"refresco\":\"refresco-que-ya-no\"}"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").value("La sesión ya no es válida"));
  }

  @Test
  void cerrar_revoca_la_sesion() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/sesion/cerrar")
                .contentType(APPLICATION_JSON)
                .content("{\"refresco\":\"refresco-bueno-1\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true));

    assertThat(KEYCLOAK.ultima("/logout")).containsEntry("refresh_token", "refresco-bueno-1");
  }

  @Test
  void cerrar_con_un_refresco_ya_invalido_no_falla() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/sesion/cerrar")
                .contentType(APPLICATION_JSON)
                .content("{\"refresco\":\"refresco-que-ya-no\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true));
  }

  @Test
  void una_entrada_sin_campos_responde_422() throws Exception {
    mockMvc
        .perform(login("{}", ip(6)))
        .andExpect(status().isUnprocessableContent())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void keycloak_caido_responde_503_sin_detalles() throws Exception {
    mockMvc
        .perform(login(credenciales("caido@vetcat.dev", "lo-que-sea"), ip(7)))
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").value("El inicio de sesión no está disponible"))
        .andExpect(jsonPath("$.data").doesNotExist());
  }

  @Test
  void el_limite_de_intentos_responde_429() throws Exception {
    mockMvc.perform(loginBueno(ip(8))).andExpect(status().isOk());
    mockMvc.perform(loginBueno(ip(8))).andExpect(status().isOk());
    mockMvc
        .perform(loginBueno(ip(8)))
        .andExpect(status().isTooManyRequests())
        .andExpect(header().exists("Retry-After"))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void el_limite_separa_ips_forwarded_aunque_compartan_proxy() throws Exception {
    // Misma conexión (proxy) para todas: la IP que cuenta es la de X-Forwarded-For.
    String proxy = ip(20);
    mockMvc
        .perform(loginBueno(proxy).header("X-Forwarded-For", "203.0.113.1"))
        .andExpect(status().isOk());
    mockMvc
        .perform(loginBueno(proxy).header("X-Forwarded-For", "203.0.113.1"))
        .andExpect(status().isOk());
    // Otra IP real tiene su propia ventana aunque comparta el proxy.
    mockMvc
        .perform(loginBueno(proxy).header("X-Forwarded-For", "203.0.113.2"))
        .andExpect(status().isOk());
    mockMvc
        .perform(loginBueno(proxy).header("X-Forwarded-For", "203.0.113.1"))
        .andExpect(status().isTooManyRequests());
  }

  @Test
  void la_sesion_de_clinicas_sigue_pidiendo_token() throws Exception {
    mockMvc.perform(get("/api/v1/sesion/clinicas")).andExpect(status().isUnauthorized());
  }
}
