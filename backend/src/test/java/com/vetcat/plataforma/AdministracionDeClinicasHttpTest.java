package com.vetcat.plataforma;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.sun.net.httpserver.HttpServer;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AdministradorNoDisponibleException;
import com.vetcat.plataforma.service.AuditoriaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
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
import org.springframework.test.web.servlet.MvcResult;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Administración de clínicas desde la plataforma (CLI-001 a CLI-006 y CLI-008). */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class AdministracionDeClinicasHttpTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String RUTA = "/api/v1/plataforma/clinicas";
  private static final UUID ACTOR = UUID.randomUUID();

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  /** Sustituye al puerto de Keycloak, que no existe hasta la fase 3. */
  @TestConfiguration
  static class AdministradorDePrueba {
    static final AtomicBoolean FALLA = new AtomicBoolean();
    static final UUID ID = UUID.randomUUID();

    @Bean
    @Primary
    RegistroAdministrador registroAdministrador() {
      return (clinicaId, nombre, correo) -> {
        if (FALLA.get()) {
          throw new AdministradorNoDisponibleException();
        }
        return ID;
      };
    }
  }

  private static final RSAKey CLAVE;
  private static final HttpServer JWKS;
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
      var rs =
          s.executeQuery("INSERT INTO catalogo.plan (nombre) VALUES ('Plan 450') RETURNING id");
      rs.next();
      plan = rs.getLong(1);
      s.execute(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo) VALUES ("
              + plan
              + ", 'mascotas', 5), ("
              + plan
              + ", 'usuarios', 3), ("
              + plan
              + ", 'veterinarios', 2)");
    }
  }

  @Autowired MockMvc mockMvc;
  @Autowired JdbcTemplate jdbc;
  @Autowired AuditoriaService auditoria;

  @BeforeEach
  void limpiaElCatalogoYLosEsquemas() {
    AdministradorDePrueba.FALLA.set(false);
    jdbc.execute(
        """
        DO $$
        DECLARE s text;
        BEGIN
          FOR s IN SELECT esquema FROM catalogo.clinica LOOP
            EXECUTE format('DROP SCHEMA IF EXISTS %I CASCADE', s);
          END LOOP;
        END $$;
        """);
    for (String tabla :
        List.of(
            "auditoria_plataforma",
            "pago_plan",
            "usuario_clinica",
            "migracion_tenant",
            "clinica")) {
      jdbc.update("DELETE FROM catalogo." + tabla);
    }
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

  private MvcResult altaCruda(String cuerpo, String... roles) throws Exception {
    return mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo)
                .header("Authorization", "Bearer " + token(roles)))
        .andReturn();
  }

  private long daDeAlta(String nombre, String zona) throws Exception {
    String cuerpo =
        ("{\"nombre\":\"%s\",\"correoContacto\":\"contacto@vetcat.dev\",\"zonaHoraria\":\"%s\","
                + "\"nombreAdministrador\":\"Ana\",\"correoAdministrador\":\"admin@vetcat.dev\","
                + "\"planId\":%d}")
            .formatted(nombre, zona, plan);
    MvcResult resultado = altaCruda(cuerpo, "super_admin");
    assertThat(resultado.getResponse().getStatus()).isEqualTo(201);
    return ((Number) JsonPath.read(resultado.getResponse().getContentAsString(), "$.data.id"))
        .longValue();
  }

  private void altaInvalida(String cuerpo) throws Exception {
    assertThat(altaCruda(cuerpo, "super_admin").getResponse().getStatus()).isEqualTo(422);
  }

  private String esquema(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT esquema FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  private String estado(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT estado FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  @Test
  void sinTokenResponde401YUnRolDeClinica403() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Sin token\"}"))
        .andExpect(status().isUnauthorized());
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"Sin permiso\",\"zonaHoraria\":\"UTC\","
                        + "\"nombreAdministrador\":\"Ana\","
                        + "\"correoAdministrador\":\"ana@vetcat.dev\",\"planId\":"
                        + plan
                        + "}")
                .header("Authorization", "Bearer " + token("clinica_admin")))
        .andExpect(status().isForbidden());
  }

  @Test
  void daDeAltaUnaClinicaActivaConEsquemaMigradoYAdministrador() throws Exception {
    long id = daDeAlta("Norte", "America/Mexico_City");

    assertThat(estado(id)).isEqualTo("ACTIVA");
    assertThat(
            jdbc.queryForObject(
                "SELECT to_regclass(esquema || '.mascota')::text FROM catalogo.clinica WHERE id = ?",
                String.class,
                id))
        .isEqualTo(esquema(id) + ".mascota");
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.usuario_clinica WHERE clinica_id = ?"
                    + " AND rol = 'clinica_admin' AND estado = 'ACTIVO'",
                Integer.class,
                id))
        .isEqualTo(1);
    assertThat(auditoria.ultimasDeClinica(id))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.ALTA_CLINICA
                    && ACTOR.equals(fila.actorKeycloakId()));
  }

  @Test
  void rechazaUnAltaInvalidaSinPersistirNada() throws Exception {
    String conPlan = ",\"planId\":" + plan;
    altaInvalida(
        "{\"nombre\":\" \",\"zonaHoraria\":\"UTC\",\"nombreAdministrador\":\"Ana\","
            + "\"correoAdministrador\":\"ana@vetcat.dev\""
            + conPlan
            + "}");
    altaInvalida(
        "{\"nombre\":\"Zona mala\",\"zonaHoraria\":\"Marte/Olimpo\","
            + "\"nombreAdministrador\":\"Ana\",\"correoAdministrador\":\"ana@vetcat.dev\""
            + conPlan
            + "}");
    altaInvalida(
        "{\"nombre\":\"Correo malo\",\"zonaHoraria\":\"UTC\","
            + "\"nombreAdministrador\":\"Ana\",\"correoAdministrador\":\"no-es-correo\""
            + conPlan
            + "}");
    altaInvalida(
        "{\"nombre\":\"Sin plan\",\"zonaHoraria\":\"UTC\",\"nombreAdministrador\":\"Ana\","
            + "\"correoAdministrador\":\"ana@vetcat.dev\"}");
    altaInvalida(
        "{\"nombre\":\"Plan inexistente\",\"zonaHoraria\":\"UTC\","
            + "\"nombreAdministrador\":\"Ana\",\"correoAdministrador\":\"ana@vetcat.dev\","
            + "\"planId\":999999}");

    assertThat(jdbc.queryForObject("SELECT count(*) FROM catalogo.clinica", Integer.class))
        .isZero();
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.auditoria_plataforma", Integer.class))
        .isZero();
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM information_schema.schemata WHERE schema_name LIKE 'clinica\\_%'",
                Integer.class))
        .isZero();
  }

  @Test
  void siFallaElAdministradorResponde503YSinQuedaClinicaNiEsquema() throws Exception {
    AdministradorDePrueba.FALLA.set(true);

    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"A medias\",\"zonaHoraria\":\"UTC\","
                        + "\"nombreAdministrador\":\"Ana\","
                        + "\"correoAdministrador\":\"ana@vetcat.dev\",\"planId\":"
                        + plan
                        + "}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.success").value(false));

    assertThat(jdbc.queryForObject("SELECT count(*) FROM catalogo.clinica", Integer.class))
        .isZero();
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM information_schema.schemata WHERE schema_name LIKE 'clinica\\_%'",
                Integer.class))
        .isZero();
  }
}
