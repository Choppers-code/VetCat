package com.vetcat.reportes;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Reporte de ventas (REP-002): por día, sin cancelados, rango y funciones. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class ReporteVentasHttpTest {

  private static final String RUTA = "/api/v1/reportes/ventas";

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
  private static Long plan;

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
                  "Ventas",
                  "ventas@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "ventas@vetcat.dev"));
      plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con reportes y ventas') RETURNING id",
              Long.class);
      for (String funcion : List.of("reportes", "ventas")) {
        jdbc.update(
            "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, ?)", plan, funcion);
      }
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica.id());
    }
    jdbc.execute("TRUNCATE " + clinica.esquema() + ".ticket RESTART IDENTITY CASCADE");
    for (String funcion : List.of("reportes", "ventas")) {
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, ?)"
              + " ON CONFLICT DO NOTHING",
          plan,
          funcion);
    }
  }

  private String como(String rol) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  private void ticket(long folio, String estado, String total, String emitido) {
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".ticket (folio, estado, total, emitido_en) VALUES (?, ?, ?::numeric, ?::timestamptz)",
        folio,
        estado,
        total,
        emitido);
  }

  @Test
  void reporta_ventas_por_dia_sin_cancelados() throws Exception {
    ticket(1, "PAGADO", "250.00", "2026-12-01T10:00:00-06");
    ticket(2, "PAGADO", "150.00", "2026-12-01T12:00:00-06");
    ticket(3, "PAGADO", "50.00", "2026-12-02T09:00:00-06");
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".ticket (folio, estado, total, emitido_en, cancelado_en, cancelado_por,"
            + " motivo_cancelacion) VALUES (4, 'CANCELADO', 100,"
            + " '2026-12-01T11:00:00-06'::timestamptz, now(), ?, 'Error')",
        UUID.randomUUID());

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-02")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets").value(3))
        .andExpect(jsonPath("$.data.total").value(450.0))
        .andExpect(jsonPath("$.data.porDia.length()").value(2))
        .andExpect(jsonPath("$.data.porDia[0].dia").value("2026-12-01"))
        .andExpect(jsonPath("$.data.porDia[0].tickets").value(2))
        .andExpect(jsonPath("$.data.porDia[0].total").value(400.0))
        .andExpect(jsonPath("$.data.porDia[1].dia").value("2026-12-02"))
        .andExpect(jsonPath("$.data.porDia[1].tickets").value(1))
        .andExpect(jsonPath("$.data.porDia[1].total").value(50.0));
  }

  @Test
  void sin_ventas_el_reporte_falla() throws Exception {
    jdbc.update("DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'ventas'", plan);
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-02")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
    jdbc.update("INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'ventas')", plan);
  }

  @Test
  void sin_reportes_el_reporte_falla() throws Exception {
    jdbc.update(
        "DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'reportes'", plan);
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-02")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
    jdbc.update(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'reportes')", plan);
  }

  @Test
  void solo_el_admin_y_sin_token_401() throws Exception {
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-02")
                .header("Authorization", como("veterinario")))
        .andExpect(status().isForbidden());
    mockMvc
        .perform(get(RUTA).param("desde", "2026-12-01").param("hasta", "2026-12-02"))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void rango_invalido_422() throws Exception {
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-02")
                .param("hasta", "2026-12-01")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2025-01-01")
                .param("hasta", "2026-12-01")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
  }
}
