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
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Reporte de vacunas aplicadas (REP-003): conteos por vacuna, versiones, rango, roles y tenant. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class ReporteVacunasHttpTest {

  private static final String RUTA = "/api/v1/reportes/vacunas";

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
  private static ClinicaResponse otra;
  private static Long plan;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;

  @BeforeEach
  void prepara() {
    if (clinica == null) {
      clinica = aprovisiona("Vacunas", "vacunas@vetcat.dev");
      otra = aprovisiona("Otra clínica", "otra@vetcat.dev");
      plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con reportes') RETURNING id",
              Long.class);
      jdbc.update(
          "UPDATE catalogo.clinica SET plan_id = ? WHERE id IN (?, ?)",
          plan,
          clinica.id(),
          otra.id());
    }
    jdbc.update(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'reportes')"
            + " ON CONFLICT DO NOTHING",
        plan);
    for (ClinicaResponse c : List.of(clinica, otra)) {
      jdbc.execute(
          ("TRUNCATE %1$s.vacuna_aplicada_version, %1$s.vacuna_aplicada, %1$s.vacuna_catalogo,"
                  + " %1$s.mascota, %1$s.propietario RESTART IDENTITY CASCADE")
              .formatted(c.esquema()));
      jdbc.update(
          "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111')"
              .formatted(c.esquema()));
    }
  }

  private ClinicaResponse aprovisiona(String nombre, String correo) {
    return aprovisionamiento.aprovisionar(
        new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo));
  }

  private String como(String rol, ClinicaResponse c) {
    return "Bearer " + tokens.emitir("usuario-" + rol, c.id(), List.of(rol));
  }

  private ResultActions pide(ClinicaResponse c, String desde, String hasta) throws Exception {
    return mockMvc.perform(
        get(RUTA)
            .param("desde", desde)
            .param("hasta", hasta)
            .header("Authorization", como("clinica_admin", c)));
  }

  /** Crea la mascota 1 de la clínica; inactiva prueba que una dosis histórica sigue contando. */
  private void mascota(ClinicaResponse c, boolean activa) {
    jdbc.update(
        ("INSERT INTO %s.mascota (propietario_id, nombre, especie, activo)"
                + " VALUES (1, 'Luna', 'PERRO', ?)")
            .formatted(c.esquema()),
        activa);
  }

  /** Crea vacunas con ids consecutivos desde 1 en una clínica recién limpiada. */
  private void vacunas(ClinicaResponse c, String... nombres) {
    for (String nombre : nombres) {
      jdbc.update(
          ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias)"
                  + " VALUES (?, 'PERRO', 30)")
              .formatted(c.esquema()),
          nombre);
    }
  }

  /** Aplicación vigente con una sola versión; devuelve su id. */
  private long aplicacion(ClinicaResponse c, long mascota, long vacuna, String fecha) {
    LocalDate dia = LocalDate.parse(fecha);
    return jdbc.queryForObject(
        ("INSERT INTO %1$s.vacuna_aplicada (mascota_id, vacuna_id, fecha_aplicacion,"
                + " intervalo_dias, proxima_dosis_calculada, proxima_dosis, veterinario_id,"
                + " actualizada_en) VALUES (?, ?, ?, 30, ?, ?, 7, now()) RETURNING id")
            .formatted(c.esquema()),
        Long.class,
        mascota,
        vacuna,
        dia,
        dia.plusDays(30),
        dia.plusDays(30));
  }

  /** Corrige la aplicación: la cabecera queda en la fecha nueva y las versiones se conservan. */
  private void corrige(ClinicaResponse c, long aplicacion, String anterior, String nueva) {
    for (int numero = 1; numero <= 2; numero++) {
      LocalDate dia = LocalDate.parse(numero == 1 ? anterior : nueva);
      jdbc.update(
          ("INSERT INTO %1$s.vacuna_aplicada_version (vacuna_aplicada_id, numero,"
                  + " fecha_aplicacion, proxima_dosis_calculada, proxima_dosis,"
                  + " proxima_dosis_ajustada, intervalo_dias, veterinario_id, autor_keycloak_id)"
                  + " VALUES (?, ?, ?, ?, ?, false, 30, 7, ?)")
              .formatted(c.esquema()),
          aplicacion,
          numero,
          dia,
          dia.plusDays(30),
          dia.plusDays(30),
          UUID.randomUUID());
    }
    LocalDate dia = LocalDate.parse(nueva);
    jdbc.update(
        ("UPDATE %1$s.vacuna_aplicada SET fecha_aplicacion = ?, proxima_dosis_calculada = ?,"
                + " proxima_dosis = ?, version = 2 WHERE id = ?")
            .formatted(c.esquema()),
        dia,
        dia.plusDays(30),
        dia.plusDays(30),
        aplicacion);
  }

  @Test
  void cuenta_por_vacuna_ordena_por_dosis_y_nombre_y_no_expone_datos_personales() throws Exception {
    mascota(clinica, false);
    vacunas(clinica, "Rabia", "Felina", "Moquillo", "Sin aplicar");
    aplicacion(clinica, 1, 1, "2026-12-01");
    aplicacion(clinica, 1, 1, "2026-12-02");
    aplicacion(clinica, 1, 2, "2026-12-03");
    aplicacion(clinica, 1, 2, "2026-12-04");
    aplicacion(clinica, 1, 3, "2026-12-05");
    aplicacion(clinica, 1, 1, "2026-11-30");
    aplicacion(clinica, 1, 1, "2027-01-01");

    String cuerpo =
        pide(clinica, "2026-12-01", "2026-12-31")
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.success").value(true))
            .andExpect(jsonPath("$.data.desde").value("2026-12-01"))
            .andExpect(jsonPath("$.data.hasta").value("2026-12-31"))
            .andExpect(jsonPath("$.data.porVacuna.length()").value(3))
            .andExpect(jsonPath("$.data.porVacuna[0].nombre").value("Felina"))
            .andExpect(jsonPath("$.data.porVacuna[0].dosis").value(2))
            .andExpect(jsonPath("$.data.porVacuna[1].nombre").value("Rabia"))
            .andExpect(jsonPath("$.data.porVacuna[1].dosis").value(2))
            .andExpect(jsonPath("$.data.porVacuna[2].nombre").value("Moquillo"))
            .andExpect(jsonPath("$.data.porVacuna[2].dosis").value(1))
            .andReturn()
            .getResponse()
            .getContentAsString();
    assertThat(cuerpo).doesNotContain("mascota", "propietario", "lote", "veterinario");
  }

  @Test
  void una_aplicacion_corregida_cuenta_una_vez_y_en_su_fecha_vigente() throws Exception {
    mascota(clinica, true);
    vacunas(clinica, "Rabia", "Felina");
    // Dos versiones dentro del rango: si se contaran versiones daría 2.
    long dentro = aplicacion(clinica, 1, 1, "2026-12-10");
    corrige(clinica, dentro, "2026-12-10", "2026-12-12");
    // Versión 1 fuera del rango; la vigente dentro.
    long movida = aplicacion(clinica, 1, 2, "2026-11-20");
    corrige(clinica, movida, "2026-11-20", "2026-12-05");

    pide(clinica, "2026-12-01", "2026-12-31")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.porVacuna.length()").value(2))
        .andExpect(jsonPath("$.data.porVacuna[0].nombre").value("Felina"))
        .andExpect(jsonPath("$.data.porVacuna[0].dosis").value(1))
        .andExpect(jsonPath("$.data.porVacuna[1].nombre").value("Rabia"))
        .andExpect(jsonPath("$.data.porVacuna[1].dosis").value(1));
    pide(clinica, "2026-11-01", "2026-11-30")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.porVacuna").isEmpty());
  }

  @Test
  void cada_clinica_cuenta_solo_sus_dosis() throws Exception {
    mascota(clinica, true);
    vacunas(clinica, "Rabia");
    aplicacion(clinica, 1, 1, "2026-12-01");
    aplicacion(clinica, 1, 1, "2026-12-02");
    mascota(otra, true);
    vacunas(otra, "Rabia");
    aplicacion(otra, 1, 1, "2026-12-01");

    pide(clinica, "2026-12-01", "2026-12-31")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.porVacuna[0].dosis").value(2));
    pide(otra, "2026-12-01", "2026-12-31")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.porVacuna[0].dosis").value(1));
  }

  @Test
  void solo_el_admin_con_la_funcion_del_plan_y_un_rango_valido() throws Exception {
    for (String rol : List.of("veterinario", "recepcionista", "cliente", "super_admin")) {
      mockMvc
          .perform(
              get(RUTA)
                  .param("desde", "2026-12-01")
                  .param("hasta", "2026-12-31")
                  .header("Authorization", como(rol, clinica)))
          .andExpect(status().isForbidden());
    }
    mockMvc
        .perform(get(RUTA).param("desde", "2026-12-01").param("hasta", "2026-12-31"))
        .andExpect(status().isUnauthorized());
    pide(clinica, "2026-12-31", "2026-12-01").andExpect(status().is(422));
    pide(clinica, "2025-01-01", "2026-12-01").andExpect(status().is(422));
    pide(clinica, "2026-13-01", "2026-12-31").andExpect(status().is(422));
    jdbc.update(
        "DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'reportes'", plan);
    pide(clinica, "2026-12-01", "2026-12-31")
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.containsString("reportes")));
  }
}
