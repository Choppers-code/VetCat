package com.vetcat.plataforma;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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
import com.vetcat.plataforma.service.AuditoriaService;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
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

  /** Doble de la Admin API de Keycloak: el alta usa el adaptador real contra él. */
  private static final AdminApiFalsa KEYCLOAK = new AdminApiFalsa();

  private static final String CORREO_ADMIN = "admin@vetcat.dev";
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
    registro.add("vetcat.keycloak.url", KEYCLOAK::url);
    registro.add("vetcat.keycloak.realm", () -> "vetcat");
    registro.add("vetcat.keycloak.admin.cliente", () -> "admin-cli");
    registro.add("vetcat.keycloak.admin.usuario", () -> AdminApiFalsa.USUARIO);
    registro.add("vetcat.keycloak.admin.clave", () -> AdminApiFalsa.CLAVE);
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
    KEYCLOAK.reinicia();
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

  private void accion(String accion, long clinicaId, int esperado) throws Exception {
    var peticion =
        post(RUTA + "/" + clinicaId + "/" + accion)
            .header("Authorization", "Bearer " + token("super_admin"));
    if ("baja".equals(accion)) {
      peticion
          .contentType(MediaType.APPLICATION_JSON)
          .content("{\"nombre\":\"" + nombre(clinicaId) + "\"}");
    }
    mockMvc.perform(peticion).andExpect(status().is(esperado));
  }

  private String nombre(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT nombre FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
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
        .perform(get(RUTA + "/1").header("Authorization", "Bearer " + token("clinica_admin")))
        .andExpect(status().isForbidden());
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
    mockMvc
        .perform(
            post(RUTA + "/1/suspender").header("Authorization", "Bearer " + token("veterinario")))
        .andExpect(status().isForbidden());
  }

  @Test
  void responde404EnUnaClinicaInexistente() throws Exception {
    String autorizacion = "Bearer " + token("super_admin");
    mockMvc
        .perform(get(RUTA + "/999999").header("Authorization", autorizacion))
        .andExpect(status().isNotFound());
    mockMvc
        .perform(
            put(RUTA + "/999999")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Otra\",\"zonaHoraria\":\"UTC\"}")
                .header("Authorization", autorizacion))
        .andExpect(status().isNotFound());
    for (String accion : List.of("suspender", "reactivar")) {
      mockMvc
          .perform(post(RUTA + "/999999/" + accion).header("Authorization", autorizacion))
          .andExpect(status().isNotFound());
    }
    mockMvc
        .perform(
            post(RUTA + "/999999/baja")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Otra\"}")
                .header("Authorization", autorizacion))
        .andExpect(status().isNotFound());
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
    UUID administrador = AdminApiFalsa.idDe(CORREO_ADMIN);
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM catalogo.usuario_clinica WHERE clinica_id = ?"
                    + " AND keycloak_id = ?"
                    + " AND rol = 'clinica_admin' AND estado = 'ACTIVO'",
                Integer.class,
                id,
                administrador))
        .isEqualTo(1);
    assertThat(KEYCLOAK.rolesDe(administrador.toString())).containsExactly("clinica_admin");
    assertThat(KEYCLOAK.destinatarios()).containsExactly(CORREO_ADMIN);
    assertThat(KEYCLOAK.acciones()).containsExactly("VERIFY_EMAIL", "UPDATE_PASSWORD");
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
    KEYCLOAK.falla();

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

  @Test
  void editaLosDatosAdministrativosYLoAudita() throws Exception {
    long id = daDeAlta("Norte", "America/Mexico_City");

    mockMvc
        .perform(
            put(RUTA + "/" + id)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"Norte Renombrada","correoContacto":"nuevo@vetcat.dev",
                     "telefonoContacto":"5551234567","zonaHoraria":"America/Bogota"}
                    """)
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Norte Renombrada"))
        .andExpect(jsonPath("$.data.correoContacto").value("nuevo@vetcat.dev"))
        .andExpect(jsonPath("$.data.telefonoContacto").value("5551234567"))
        .andExpect(jsonPath("$.data.zonaHoraria").value("America/Bogota"));

    assertThat(nombre(id)).isEqualTo("Norte Renombrada");
    assertThat(auditoria.ultimasDeClinica(id))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.EDICION_CLINICA
                    && ACTOR.equals(fila.actorKeycloakId()));

    mockMvc
        .perform(
            put(RUTA + "/" + id)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Norte\",\"zonaHoraria\":\"Marte/Olimpo\"}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isUnprocessableContent());
    mockMvc
        .perform(
            put(RUTA + "/999999")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Otra\",\"zonaHoraria\":\"UTC\"}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.success").value(false));

    assertThat(nombre(id)).isEqualTo("Norte Renombrada");
  }

  @Test
  void suspendeYReactivaSoloEnLasTransicionesValidas() throws Exception {
    long norte = daDeAlta("Norte", "UTC");
    long sur = daDeAlta("Sur", "UTC");

    accion("suspender", norte, 200);
    assertThat(estado(norte)).isEqualTo("SUSPENDIDA");
    assertThat(estado(sur)).isEqualTo("ACTIVA");
    accion("suspender", norte, 409);
    accion("reactivar", norte, 200);
    assertThat(estado(norte)).isEqualTo("ACTIVA");
    accion("reactivar", norte, 409);

    assertThat(auditoria.ultimasDeClinica(norte))
        .filteredOn(fila -> fila.accion() == AccionDePlataforma.CAMBIO_ESTADO_CLINICA)
        .hasSize(2)
        .allMatch(fila -> ACTOR.equals(fila.actorKeycloakId()));
  }

  @Test
  void laBajaConservaLosDatosYNoSeReactiva() throws Exception {
    long id = daDeAlta("Baja", "UTC");
    String esquema = esquema(id);
    jdbc.update(
        "INSERT INTO " + esquema + ".propietario (nombre, telefono) VALUES ('Ana', '5511111111')");
    jdbc.update(
        "INSERT INTO "
            + esquema
            + ".mascota (propietario_id, nombre, especie)"
            + " VALUES (1, 'Luna', 'PERRO')");

    mockMvc
        .perform(
            post(RUTA + "/" + id + "/baja")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Otro nombre\"}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isUnprocessableContent());
    assertThat(estado(id)).isEqualTo("ACTIVA");

    accion("baja", id, 200);
    assertThat(estado(id)).isEqualTo("BAJA");
    assertThat(auditoria.ultimasDeClinica(id))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.CAMBIO_ESTADO_CLINICA
                    && fila.detalle().contains("-> BAJA")
                    && ACTOR.equals(fila.actorKeycloakId()));
    assertThat(
            jdbc.queryForObject("SELECT to_regclass(?)::text", String.class, esquema + ".mascota"))
        .isNotNull();
    assertThat(jdbc.queryForObject("SELECT count(*) FROM " + esquema + ".mascota", Integer.class))
        .isEqualTo(1);
    mockMvc
        .perform(
            post(RUTA + "/" + id + "/baja")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"No coincide\"}")
                .header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isConflict());
    accion("reactivar", id, 409);
    accion("suspender", id, 409);
    accion("baja", id, 409);
  }

  @Test
  void elDetalleDeUnaClinicaNoMezclaDatosDeOtra() throws Exception {
    long norte = daDeAlta("Norte", "UTC");
    long sur = daDeAlta("Sur", "UTC");
    String esquemaSur = esquema(sur);
    jdbc.update(
        "INSERT INTO "
            + esquemaSur
            + ".propietario (nombre, telefono)"
            + " VALUES ('Ana', '5511111111')");
    jdbc.update(
        "INSERT INTO "
            + esquemaSur
            + ".mascota (propietario_id, nombre, especie)"
            + " VALUES (1, 'Luna', 'PERRO')");

    mockMvc
        .perform(get(RUTA + "/" + norte).header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Norte"))
        .andExpect(jsonPath("$.data.mascotasActivas").value(0));
    mockMvc
        .perform(get(RUTA + "/" + sur).header("Authorization", "Bearer " + token("super_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Sur"))
        .andExpect(jsonPath("$.data.mascotasActivas").value(1));
  }

  @Test
  void elDetalleMuestraPlanVigenciaUsoYUltimaActividadSinDatosClinicos() throws Exception {
    long id = daDeAlta("Detalle", "UTC");
    String esquema = esquema(id);
    LocalDate hasta = LocalDate.now().plusDays(20);
    jdbc.update(
        "INSERT INTO catalogo.pago_plan (clinica_id, monto, periodo_desde, periodo_hasta, autor)"
            + " VALUES (?, 100.00, ?, ?, 'prueba')",
        id,
        hasta.minusDays(30),
        hasta);
    jdbc.update(
        "INSERT INTO " + esquema + ".propietario (nombre, telefono) VALUES ('Ana', '5511111111')");
    jdbc.update(
        "INSERT INTO "
            + esquema
            + ".mascota (propietario_id, nombre, especie)"
            + " VALUES (1, 'Luna', 'PERRO')");
    Instant actividad = Instant.parse("2030-01-02T03:04:05Z");
    jdbc.update(
        "INSERT INTO catalogo.auditoria_plataforma"
            + " (actor_keycloak_id, accion, clinica_id, detalle, creada_en)"
            + " VALUES (?, 'CAMBIO_ESTADO_CLINICA', ?, 'prueba', ?)",
        UUID.randomUUID(),
        id,
        Timestamp.from(actividad));

    String cuerpo =
        mockMvc
            .perform(get(RUTA + "/" + id).header("Authorization", "Bearer " + token("super_admin")))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.estado").value("ACTIVA"))
            .andExpect(jsonPath("$.data.plan").value("Plan 450"))
            .andExpect(jsonPath("$.data.vigenteHasta").value(hasta.toString()))
            .andExpect(jsonPath("$.data.usuariosActivos").value(1))
            .andExpect(jsonPath("$.data.mascotasActivas").value(1))
            .andExpect(jsonPath("$.data.ultimaActividad").exists())
            .andExpect(jsonPath("$.data.limites.length()").value(3))
            .andReturn()
            .getResponse()
            .getContentAsString();

    assertThat(cuerpo).doesNotContain("Luna").doesNotContain("Ana");
    assertThat(Instant.parse(JsonPath.read(cuerpo, "$.data.ultimaActividad"))).isEqualTo(actividad);
    List<Map<String, Object>> limites = JsonPath.read(cuerpo, "$.data.limites");
    assertThat(limites)
        .anySatisfy(
            limite -> {
              assertThat(limite.get("recurso")).isEqualTo("mascotas");
              assertThat(limite.get("maximo")).isEqualTo(5);
              assertThat(((Number) limite.get("uso")).longValue()).isEqualTo(1);
            });
  }
}
