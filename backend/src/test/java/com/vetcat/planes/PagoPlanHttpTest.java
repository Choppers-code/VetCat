package com.vetcat.planes;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.sun.net.httpserver.HttpServer;
import com.vetcat.plataforma.entity.AccionDePlataforma;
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
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Pagos del plan (PLA-006): extienden la vigencia, se suman si llegan antes del vencimiento y
 * reactivan una clínica suspendida. Solo super_admin.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class PagoPlanHttpTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String RUTA = "/api/v1/plataforma/clinicas/%d/pagos";
  private static final UUID ACTOR = UUID.randomUUID();

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final RSAKey CLAVE;
  private static final HttpServer JWKS;
  private static Long clinica;
  private static Long plan;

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
      ResultSet rs =
          s.executeQuery("INSERT INTO catalogo.plan (nombre) VALUES ('Plan pago') RETURNING id");
      rs.next();
      plan = rs.getLong(1);
      rs =
          s.executeQuery(
              "INSERT INTO catalogo.clinica (nombre, zona_horaria, plan_id) VALUES ('Clinica pago', 'UTC', "
                  + plan
                  + ") RETURNING id");
      rs.next();
      clinica = rs.getLong(1);
    }
  }

  @Autowired MockMvc mockMvc;
  @Autowired JdbcTemplate jdbc;
  @Autowired AuditoriaService auditoria;

  @BeforeEach
  void limpiaElPagoYLaClinica() {
    jdbc.update("UPDATE catalogo.clinica SET estado = 'ACTIVA' WHERE id = ?", clinica);
    jdbc.update("DELETE FROM catalogo.pago_plan WHERE clinica_id = ?", clinica);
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

  private void paga(String desde, String hasta) throws Exception {
    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":100.00,"periodoDesde":"%s","periodoHasta":"%s"}"""
                        .formatted(desde, hasta))
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isCreated());
  }

  @Test
  void registra_un_pago_y_extiende_la_vigencia() throws Exception {
    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":100.00,"periodoDesde":"2026-12-01","periodoHasta":"2027-01-01"}""")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.clinicaId").value(clinica))
        .andExpect(jsonPath("$.data.periodoDesde").value("2026-12-01"))
        .andExpect(jsonPath("$.data.vigenteHasta").value("2027-01-01"))
        .andExpect(jsonPath("$.data.reactivada").value(false));

    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.pago_plan WHERE clinica_id = ?",
                Integer.class,
                clinica))
        .isEqualTo(1);
    assertThat(auditoria.ultimasDeClinica(clinica))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.PAGO_REGISTRADO
                    && ACTOR.equals(fila.actorKeycloakId())
                    && fila.detalle().contains("2027-01-01"));
  }

  @Test
  void suma_el_periodo_si_se_paga_antes_del_vencimiento() throws Exception {
    paga("2026-12-01", "2027-01-01");

    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":50.00,"periodoDesde":"2026-12-15","periodoHasta":"2027-01-15"}""")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.periodoDesde").value("2027-01-01"))
        .andExpect(jsonPath("$.data.vigenteHasta").value("2027-02-01"));
  }

  @Test
  void reactiva_una_clinica_suspendida() throws Exception {
    jdbc.update("UPDATE catalogo.clinica SET estado = 'SUSPENDIDA' WHERE id = ?", clinica);

    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":100.00,"periodoDesde":"2026-12-01","periodoHasta":"2027-01-01"}""")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.reactivada").value(true));

    assertThat(
            jdbc.queryForObject(
                "SELECT estado FROM catalogo.clinica WHERE id = ?", String.class, clinica))
        .isEqualTo("ACTIVA");
  }

  @Test
  void un_pago_no_reactiva_una_clinica_dada_de_baja() throws Exception {
    jdbc.update("UPDATE catalogo.clinica SET estado = 'BAJA' WHERE id = ?", clinica);

    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":100.00,"periodoDesde":"2026-12-01","periodoHasta":"2027-01-01"}""")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    assertThat(
            jdbc.queryForObject(
                "SELECT estado FROM catalogo.clinica WHERE id = ?", String.class, clinica))
        .isEqualTo("BAJA");
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.pago_plan WHERE clinica_id = ?",
                Integer.class,
                clinica))
        .isZero();
    assertThat(auditoria.ultimasDeClinica(clinica))
        .noneMatch(fila -> fila.accion() == AccionDePlataforma.PAGO_REGISTRADO);
  }

  @Test
  void rechaza_un_periodo_invertido() throws Exception {
    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":100.00,"periodoDesde":"2027-01-01","periodoHasta":"2026-12-01"}""")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.pago_plan WHERE clinica_id = ?",
                Integer.class,
                clinica))
        .isZero();
  }

  @Test
  void un_rol_de_clinica_recibe_403() throws Exception {
    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"monto":10,"periodoDesde":"2026-12-01","periodoHasta":"2027-01-01"}""")
                .header("Authorization", "Bearer " + token("veterinario")))
        .andExpect(status().isForbidden());
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc
        .perform(
            post(RUTA.formatted(clinica))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"monto\":10}"))
        .andExpect(status().isUnauthorized());
  }
}
