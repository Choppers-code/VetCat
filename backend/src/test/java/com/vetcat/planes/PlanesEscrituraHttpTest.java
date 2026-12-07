package com.vetcat.planes;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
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
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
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
 * Catálogo escribible de planes (PLA-001): alta, edición, duplicados, funciones y límites, y
 * auditoría. Solo super_admin.
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class PlanesEscrituraHttpTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String RUTA = "/api/v1/plataforma/planes";
  private static final UUID ACTOR = UUID.randomUUID();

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
  }

  @Autowired MockMvc mockMvc;
  @Autowired JdbcTemplate jdbc;
  @Autowired AuditoriaService auditoria;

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

  private long crea(String nombre) throws Exception {
    String cuerpo =
        """
        {"nombre":"%s","activo":true,"funciones":["ventas"],"limites":{"mascotas":50}}"""
            .formatted(nombre);
    String respuesta =
        mockMvc
            .perform(
                post(RUTA)
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(cuerpo)
                    .header("Authorization", "Bearer " + token("super_admin")))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return ((Number) JsonPath.read(respuesta, "$.data.id")).longValue();
  }

  @Test
  void crea_el_plan_con_funciones_limites_y_auditoria() throws Exception {
    String nombre = "Basico " + System.nanoTime();

    long id = crea(nombre);

    assertThat(
            jdbc.queryForObject("SELECT nombre FROM catalogo.plan WHERE id = ?", String.class, id))
        .isEqualTo(nombre);
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'ventas'",
                Integer.class,
                id))
        .isEqualTo(1);
    assertThat(
            jdbc.queryForObject(
                "SELECT maximo FROM catalogo.plan_limite WHERE plan_id = ? AND recurso = 'mascotas'",
                Integer.class,
                id))
        .isEqualTo(50);
    assertThat(auditoria.ultimasDeClinica(null))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.ALTA_PLAN
                    && fila.detalle().contains(nombre)
                    && ACTOR.equals(fila.actorKeycloakId()));
  }

  @Test
  void edita_el_plan_y_lo_audita() throws Exception {
    String nombre = "Editable " + System.nanoTime();
    long id = crea(nombre);

    mockMvc
        .perform(
            put(RUTA + "/" + id)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"%s","descripcion":"Cambiado","activo":false,"funciones":["ventas","turno_caja"],"limites":{"mascotas":80}}"""
                        .formatted(nombre + " editado"))
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.descripcion").value("Cambiado"))
        .andExpect(jsonPath("$.data.activo").value(false))
        .andExpect(jsonPath("$.data.limites.mascotas").value(80));

    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.plan_funcion WHERE plan_id = ?", Integer.class, id))
        .isEqualTo(2);
    List<AuditoriaPlataforma> filas = auditoria.ultimasDeClinica(null);
    assertThat(filas.stream().anyMatch(f -> f.accion() == AccionDePlataforma.CAMBIO_PLAN_CATALOGO))
        .isTrue();
  }

  @Test
  void rechaza_un_nombre_duplicado() throws Exception {
    String nombre = "Duplicado " + System.nanoTime();
    crea(nombre);

    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"%s","funciones":["ventas"]}"""
                        .formatted(nombre))
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void rechaza_una_funcion_sin_su_requisito() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"Sin ventas %d","funciones":["inventario"]}"""
                        .formatted(System.nanoTime()))
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").value("La función inventario requiere ventas"));
  }

  @Test
  void rechaza_un_limite_no_positivo() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"Limite cero %d","funciones":["ventas"],"limites":{"mascotas":0}}"""
                        .formatted(System.nanoTime()))
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void un_rol_de_clinica_recibe_403() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Ajeno\"}")
                .header("Authorization", "Bearer " + token("veterinario")))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Sin token\"}"))
        .andExpect(status().isUnauthorized());
  }
}
