package com.vetcat.facturacion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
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
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Turno de caja y arqueo (FAC-009 y FAC-010). */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class TurnosHttpTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  @TestConfiguration
  static class AdministradorDePrueba {
    @Bean
    @Primary
    RegistroAdministrador registroAdministrador() {
      return (clinicaId, nombre, correo) -> UUID.randomUUID();
    }
  }

  @DynamicPropertySource
  static void conexion(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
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

  private static ClinicaResponse clinica;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;

  @BeforeEach
  void preparaLaClinica() {
    if (clinica == null) {
      clinica =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Caja",
                  "turnos@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "turnos@vetcat.dev"));
      Long plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con caja') RETURNING id", Long.class);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'ventas')", plan);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'turno_caja')", plan);
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica.id());
    }
    String e = clinica.esquema();
    // TRUNCATE no dispara los triggers de inmutabilidad de tickets emitidos.
    jdbc.execute(
        "TRUNCATE "
            + e
            + ".pago, "
            + e
            + ".turno_caja, "
            + e
            + ".linea_ticket, "
            + e
            + ".ticket, "
            + e
            + ".concepto RESTART IDENTITY CASCADE");
  }

  private String como(String rol) {
    return "Bearer " + tokens.emitir(UUID.randomUUID().toString(), clinica.id(), List.of(rol));
  }

  @Test
  void abre_cierra_y_arqua_el_turno() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":500}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.fondo").value(500.0));

    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".ticket (folio, estado, total, emitido_en)"
            + " VALUES (1, 'PAGADO', 250, now())");
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".pago (ticket_id, recibido, cambio, turno_id)"
            + " VALUES (1, 300, 50, 1)");

    mockMvc
        .perform(
            post("/api/v1/caja/turnos/cerrar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"contado\":740}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.esperado").value(750.0))
        .andExpect(jsonPath("$.data.diferencia").value(-10.0));

    mockMvc
        .perform(get("/api/v1/caja/turnos").header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());

    mockMvc
        .perform(get("/api/v1/caja/turnos/1").header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.esperado").value(750.0))
        .andExpect(jsonPath("$.data.diferencia").value(-10.0))
        .andExpect(jsonPath("$.data.cerradoEn").isNotEmpty());
  }

  @Test
  void dos_aperturas_simultaneas_solo_una_gana() throws Exception {
    ExecutorService pool = Executors.newFixedThreadPool(2);
    CountDownLatch salida = new CountDownLatch(1);
    Callable<Integer> abre =
        () -> {
          salida.await();
          return mockMvc
              .perform(
                  post("/api/v1/caja/turnos")
                      .contentType(MediaType.APPLICATION_JSON)
                      .content("{\"fondo\":100}")
                      .header("Authorization", como("recepcionista")))
              .andReturn()
              .getResponse()
              .getStatus();
        };
    Future<Integer> primera = pool.submit(abre);
    Future<Integer> segunda = pool.submit(abre);
    salida.countDown();
    assertThat(List.of(primera.get(15, TimeUnit.SECONDS), segunda.get(15, TimeUnit.SECONDS)))
        .containsExactlyInAnyOrder(201, 409);
    pool.shutdownNow();
  }

  @Test
  void no_abre_dos_turnos_ni_cierra_sin_turno() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":0}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated());
    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":0}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isConflict());
  }

  @Test
  void el_admin_no_abre_ni_cierra_el_turno() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":100}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isForbidden());

    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":100}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated());

    mockMvc
        .perform(
            post("/api/v1/caja/turnos/cerrar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"contado\":100}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isForbidden());

    mockMvc
        .perform(get("/api/v1/caja/turnos").header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.fondo").value(100.0));
  }

  @Test
  void sin_turno_abierto_no_se_cobra() throws Exception {
    long concepto =
        jdbc.queryForObject(
            "INSERT INTO "
                + clinica.esquema()
                + ".concepto (nombre, tipo, precio) VALUES ('Consulta', 'SERVICIO', 250)"
                + " RETURNING id",
            Long.class);
    String respuesta =
        mockMvc
            .perform(
                post("/api/v1/tickets")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content("{\"lineas\":[{\"conceptoId\":" + concepto + ",\"cantidad\":1}]}")
                    .header("Authorization", como("recepcionista")))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    long ticketId = ((Number) JsonPath.read(respuesta, "$.data.id")).longValue();

    mockMvc
        .perform(
            post("/api/v1/tickets/" + ticketId + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":0}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated());

    mockMvc
        .perform(
            post("/api/v1/tickets/" + ticketId + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("PAGADO"));
  }

  @Test
  void no_cancela_un_ticket_de_un_turno_cerrado() throws Exception {
    String e = clinica.esquema();
    long turno =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".turno_caja (abierto_por, fondo, cerrado_en, cerrado_por, contado, esperado,"
                + " diferencia) VALUES ('"
                + UUID.randomUUID()
                + "', 0, now(), '"
                + UUID.randomUUID()
                + "', 100, 100, 0) RETURNING id",
            Long.class);
    long ticket =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".ticket (folio, estado, total, emitido_en) VALUES (1, 'PAGADO', 100, now())"
                + " RETURNING id",
            Long.class);
    jdbc.update(
        "INSERT INTO " + e + ".pago (ticket_id, recibido, cambio, turno_id) VALUES (?, 100, 0, ?)",
        ticket,
        turno);

    mockMvc
        .perform(
            post("/api/v1/tickets/" + ticket + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Ya se cerró la caja\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void el_veterinario_no_abre_turno() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/caja/turnos")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"fondo\":0}")
                .header("Authorization", como("veterinario")))
        .andExpect(status().isForbidden());
  }
}
