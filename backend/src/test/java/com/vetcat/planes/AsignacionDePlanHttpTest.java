package com.vetcat.planes;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.sun.net.httpserver.HttpServer;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.entity.AuditoriaPlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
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
 * Asignación de plan a una clínica (PLA-002) de punta a punta: solo super_admin, plan activo,
 * auditoría con plan anterior y nuevo, y 422 si el plan está inactivo.
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class AsignacionDePlanHttpTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String RUTA = "/api/v1/plataforma/clinicas/%d/plan";
  private static final UUID ACTOR = UUID.randomUUID();

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final RSAKey CLAVE;
  private static final HttpServer JWKS;
  private static Long clinica;
  private static Long planActivo;
  private static Long planInactivo;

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
  static void preparaElCatalogo() throws SQLException {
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
      clinica = insertaClinica(s);
      planActivo = insertaPlan(s, "Activo", true);
      planInactivo = insertaPlan(s, "Inactivo", false);
    }
  }

  private static long insertaClinica(Statement s) throws SQLException {
    ResultSet rs =
        s.executeQuery(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES ('Clinica plan', 'UTC')"
                + " RETURNING id");
    rs.next();
    return rs.getLong(1);
  }

  private static long insertaPlan(Statement s, String nombre, boolean activo) throws SQLException {
    ResultSet rs =
        s.executeQuery(
            "INSERT INTO catalogo.plan (nombre, activo) VALUES ('"
                + nombre
                + "', "
                + activo
                + ") RETURNING id");
    rs.next();
    return rs.getLong(1);
  }

  @Autowired MockMvc mockMvc;
  @Autowired JdbcTemplate jdbc;
  @Autowired AuditoriaService auditoria;

  @BeforeEach
  void limpiaLaClinicaYLaAuditoria() {
    jdbc.update("UPDATE catalogo.clinica SET plan_id = NULL WHERE id = ?", clinica);
    jdbc.update("DELETE FROM catalogo.auditoria_plataforma WHERE clinica_id = ?", clinica);
  }

  private static String token(String... roles) {
    Instant ahora = Instant.now().truncatedTo(ChronoUnit.SECONDS);
    JwtClaimsSet reclamaciones =
        JwtClaimsSet.builder()
            .issuer(EMISOR)
            .subject(ACTOR.toString())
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
  void asigna_el_plan_y_lo_audita() throws Exception {
    mockMvc
        .perform(
            put(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"planId\": " + planActivo + "}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.clinicaId").value(clinica))
        .andExpect(jsonPath("$.data.planId").value(planActivo))
        .andExpect(jsonPath("$.data.planNombre").value("Activo"));

    assertThat(
            jdbc.queryForObject(
                "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica))
        .isEqualTo(planActivo);
    List<AuditoriaPlataforma> filas = auditoria.ultimasDeClinica(clinica);
    assertThat(filas).hasSize(1);
    assertThat(filas.get(0).accion()).isEqualTo(AccionDePlataforma.CAMBIO_PLAN);
    assertThat(filas.get(0).actorKeycloakId()).isEqualTo(ACTOR);
    assertThat(filas.get(0).detalle()).contains("sin plan").contains("Activo");
  }

  @Test
  void rechaza_un_plan_inactivo_sin_cambiar_ni_auditar() throws Exception {
    mockMvc
        .perform(
            put(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"planId\": " + planInactivo + "}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    assertThat(
            jdbc.queryForObject(
                "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica))
        .isNull();
    assertThat(auditoria.ultimasDeClinica(clinica)).isEmpty();
  }

  @Test
  void rechaza_una_clinica_inexistente() throws Exception {
    mockMvc
        .perform(
            put(RUTA.formatted(999999L))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"planId\": " + planActivo + "}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void un_rol_de_clinica_recibe_403() throws Exception {
    mockMvc
        .perform(
            put(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"planId\": " + planActivo + "}")
                .header("Authorization", "Bearer " + token("veterinario")))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc
        .perform(
            put(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"planId\": " + planActivo + "}"))
        .andExpect(status().isUnauthorized());
  }
}
