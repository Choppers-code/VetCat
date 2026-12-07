package com.vetcat.reportes;

import static org.assertj.core.api.Assertions.assertThat;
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
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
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

/** Reporte de citas (REP-001): conteos por estado y veterinario, rango y roles. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class ReporteCitasHttpTest {

  private static final String RUTA = "/api/v1/reportes/citas";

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
                  "Reportes",
                  "reportes@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "reportes@vetcat.dev"));
      plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con reportes') RETURNING id",
              Long.class);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'reportes')", plan);
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica.id());
      jdbc.update(
          "INSERT INTO "
              + clinica.esquema()
              + ".propietario (nombre, telefono) VALUES ('Ana', '5511111111')");
      jdbc.update(
          "INSERT INTO "
              + clinica.esquema()
              + ".mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'PERRO')");
    }
    jdbc.update("TRUNCATE " + clinica.esquema() + ".cita RESTART IDENTITY CASCADE");
  }

  private String como(String rol) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  /** Cita a las 10:00 de la zona de la clínica del día indicado. */
  private void cita(LocalDate dia, int hora, String estado, long veterinarioId) {
    OffsetDateTime inicio =
        dia.atTime(hora, 0).atZone(ZoneId.of("America/Mexico_City")).toOffsetDateTime();
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".cita (mascota_id, veterinario_id, tipo, direccion, inicio, fin, estado)"
            + " VALUES (1, ?, 'DOMICILIO', 'Calle 1', ?, ?, ?)",
        veterinarioId,
        inicio,
        inicio.plusMinutes(30),
        estado);
  }

  /** Una cita cancelada exige quién y por qué (CHECK de la agenda). */
  private void citaCancelada(LocalDate dia, int hora, long veterinarioId) {
    OffsetDateTime inicio =
        dia.atTime(hora, 0).atZone(ZoneId.of("America/Mexico_City")).toOffsetDateTime();
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".cita (mascota_id, veterinario_id, tipo, direccion, inicio, fin, estado,"
            + " cancelada_por, motivo_cancelacion)"
            + " VALUES (1, ?, 'DOMICILIO', 'Calle 1', ?, ?, 'CANCELADA', ?, 'Prueba')",
        veterinarioId,
        inicio,
        inicio.plusMinutes(30),
        veterinarioId);
  }

  private static String hoy() {
    return LocalDate.now(ZoneOffset.UTC).minusDays(1).toString();
  }

  @Test
  void cuenta_por_estado_y_por_veterinario_con_sus_porcentajes() throws Exception {
    String dia = hoy();
    cita(LocalDate.parse(dia), 9, "PENDIENTE", 101);
    cita(LocalDate.parse(dia), 10, "PENDIENTE", 102);
    cita(LocalDate.parse(dia), 11, "CONFIRMADA", 101);
    cita(LocalDate.parse(dia), 12, "ATENDIDA", 102);
    citaCancelada(LocalDate.parse(dia), 13, 101);

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", dia)
                .param("hasta", dia)
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.total").value(5))
        .andExpect(jsonPath("$.data.porEstado[0].estado").value("PENDIENTE"))
        .andExpect(jsonPath("$.data.porEstado[0].citas").value(2))
        .andExpect(jsonPath("$.data.porEstado[0].porcentaje").value(40.0))
        .andExpect(jsonPath("$.data.porVeterinario[0].veterinarioId").value(101))
        .andExpect(jsonPath("$.data.porVeterinario[0].citas").value(3));
  }

  @Test
  void un_rango_sin_citas_devuelve_ceros() throws Exception {
    String dia = hoy();

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", dia)
                .param("hasta", dia)
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.total").value(0))
        .andExpect(jsonPath("$.data.porEstado[0].citas").value(0))
        .andExpect(jsonPath("$.data.porVeterinario").isEmpty());
  }

  @Test
  void rechaza_rango_invertido_o_mayor_al_maximo() throws Exception {
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-10")
                .param("hasta", "2026-12-01")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2024-01-01")
                .param("hasta", "2026-01-01")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
  }

  @Test
  void un_mes_con_10000_citas_responde_en_menos_de_3_segundos() throws Exception {
    String sql =
        "INSERT INTO "
            + clinica.esquema()
            + ".cita (mascota_id, veterinario_id, tipo, direccion, inicio, fin, estado)"
            + " VALUES (1, ?, 'DOMICILIO', 'Calle 1', ?, ?, ?)";
    OffsetDateTime base =
        LocalDate.parse("2026-11-01")
            .atStartOfDay(ZoneId.of("America/Mexico_City"))
            .toOffsetDateTime();
    String[] estados = {"PENDIENTE", "CONFIRMADA", "ATENDIDA", "NO_ASISTIO"};
    List<Object[]> filas = new ArrayList<>();
    for (int i = 0; i < 10_000; i++) {
      OffsetDateTime inicio = base.plusMinutes(30L * (i / 100));
      filas.add(
          new Object[] {
            101L + (i % 100), inicio, inicio.plusMinutes(30), estados[i % estados.length]
          });
    }
    jdbc.batchUpdate(sql, filas);

    long marca = System.nanoTime();
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-11-01")
                .param("hasta", "2026-11-30")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.total").value(10_000));
    long milisegundos = (System.nanoTime() - marca) / 1_000_000;

    assertThat(milisegundos).as("SC-005: un mes con 10 000 citas").isLessThan(3_000);
  }

  @Test
  void solo_el_clinica_admin_y_con_la_funcion_del_plan() throws Exception {
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", hoy())
                .param("hasta", hoy())
                .header("Authorization", como("veterinario")))
        .andExpect(status().isForbidden());

    mockMvc
        .perform(get(RUTA).param("desde", hoy()).param("hasta", hoy()))
        .andExpect(status().isUnauthorized());
  }
}
