package com.vetcat.planes;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.sun.net.httpserver.HttpServer;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Catálogo de planes de la plataforma (PLA-001): el super_admin ve funciones y límites, y un rol de
 * clínica no entra.
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class PlanesHttpTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String RUTA = "/api/v1/plataforma/planes";

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final RSAKey CLAVE;
  private static final HttpServer JWKS;

  static {
    try {
      CLAVE = new RSAKeyGenerator(2048).keyID("prueba").generate();
      JWKS = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
      JWKS.createContext(
          "/certs",
          intercambio -> {
            byte[] cuerpo = new JWKSet(CLAVE.toPublicJWK()).toString().getBytes(UTF_8);
            intercambio.getResponseHeaders().add("Content-Type", "application/json");
            intercambio.sendResponseHeaders(200, cuerpo.length);
            try (OutputStream salida = intercambio.getResponseBody()) {
              salida.write(cuerpo);
            }
          });
      JWKS.start();
    } catch (Exception excepcion) {
      throw new IllegalStateException("No se pudo levantar el JWKS de prueba", excepcion);
    }
  }

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
    registro.add("vetcat.identidad.emisor", () -> EMISOR);
    registro.add(
        "vetcat.identidad.jwk-set-uri",
        () -> "http://127.0.0.1:" + JWKS.getAddress().getPort() + "/certs");
  }

  @BeforeAll
  static void migraYPreparaElCatalogo() throws SQLException {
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

    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(
          "INSERT INTO catalogo.plan (nombre, descripcion) VALUES ('Basico', 'Plan de entrada')");
      s.execute(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " SELECT id, 'portal_cliente' FROM catalogo.plan WHERE nombre = 'Basico'");
      s.execute(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " SELECT id, 'ventas' FROM catalogo.plan WHERE nombre = 'Basico'");
      s.execute(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo)"
              + " SELECT id, 'mascotas', 50 FROM catalogo.plan WHERE nombre = 'Basico'");

      s.execute("INSERT INTO catalogo.plan (nombre) VALUES ('Pro')");
      s.execute(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " SELECT id, 'ventas' FROM catalogo.plan WHERE nombre = 'Pro'");
      s.execute(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " SELECT id, 'turno_caja' FROM catalogo.plan WHERE nombre = 'Pro'");
      s.execute(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " SELECT id, 'inventario' FROM catalogo.plan WHERE nombre = 'Pro'");
      s.execute(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo)"
              + " SELECT id, 'usuarios', 10 FROM catalogo.plan WHERE nombre = 'Pro'");
    }
  }

  @Autowired MockMvc mockMvc;

  private static String token(String... roles) {
    Instant ahora = Instant.now().truncatedTo(ChronoUnit.SECONDS);
    JwtClaimsSet reclamaciones =
        JwtClaimsSet.builder()
            .issuer(EMISOR)
            .subject("admin-1")
            .issuedAt(ahora)
            .expiresAt(ahora.plus(5, ChronoUnit.MINUTES))
            .claim("realm_access", Map.of("roles", List.of(roles)))
            .build();
    JwsHeader cabecera = JwsHeader.with(SignatureAlgorithm.RS256).keyId(CLAVE.getKeyID()).build();
    return new NimbusJwtEncoder(new ImmutableJWKSet<>(new JWKSet(CLAVE)))
        .encode(JwtEncoderParameters.from(cabecera, reclamaciones))
        .getTokenValue();
  }

  @Test
  void el_super_admin_ve_el_catalogo_con_funciones_y_limites() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].nombre").value("Basico"))
        .andExpect(jsonPath("$.data[0].funciones[0]").value("portal_cliente"))
        .andExpect(jsonPath("$.data[0].funciones[1]").value("ventas"))
        .andExpect(jsonPath("$.data[0].limites.mascotas").value(50))
        .andExpect(jsonPath("$.data[1].nombre").value("Pro"));
  }

  @Test
  void un_rol_de_clinica_recibe_403_con_el_sobre() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", "Bearer " + token("veterinario")))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").doesNotExist());
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
  }
}
