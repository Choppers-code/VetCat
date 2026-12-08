package com.vetcat.planes;

import static org.assertj.core.api.Assertions.assertThat;

import com.vetcat.catalogo.repository.PagoPlanRepository;
import com.vetcat.planes.service.SuspensionDeClinicasService;
import com.vetcat.planes.service.VigenciaDePlan;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Vigencia y suspensión automática (PLA-006 y PLA-007): la gracia de 3 días, el cambio de estado
 * auditado y la idempotencia del proceso.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
class SuspensionDeClinicasTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static Long plan;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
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
          s.executeQuery(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Plan vigencia') RETURNING id");
      rs.next();
      plan = rs.getLong(1);
    }
  }

  @Autowired JdbcTemplate jdbc;
  @Autowired SuspensionDeClinicasService suspension;
  @Autowired VigenciaDePlan vigencia;
  @Autowired PagoPlanRepository pagos;
  @Autowired AuditoriaService auditoria;

  /** Crea una clínica con un plan y, si se indica, un único pago que vence en esa fecha. */
  private long clinica(String nombre, LocalDate venceEl) {
    Long clinicaId =
        jdbc.queryForObject(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria, plan_id)"
                + " VALUES (?, 'UTC', ?) RETURNING id",
            Long.class,
            nombre,
            plan);
    if (venceEl != null) {
      jdbc.update(
          "INSERT INTO catalogo.pago_plan"
              + " (clinica_id, monto, periodo_desde, periodo_hasta, autor)"
              + " VALUES (?, 100.00, ?, ?, 'prueba')",
          clinicaId,
          venceEl.minusMonths(1),
          venceEl);
    }
    return clinicaId;
  }

  private String estado(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT estado FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  @Test
  void dentro_de_la_gracia_la_clinica_sigue_activa() {
    long clinica = clinica("Gracia", LocalDate.now(ZoneOffset.UTC).minusDays(2));

    suspension.suspenderVencidas();

    assertThat(estado(clinica)).isEqualTo("ACTIVA");
  }

  @Test
  void suspende_al_cuarto_dia_y_lo_audita() {
    long clinica = clinica("Sin pagar", LocalDate.now(ZoneOffset.UTC).minusDays(4));

    assertThat(suspension.suspenderVencidas()).isPositive();
    assertThat(estado(clinica)).isEqualTo("SUSPENDIDA");
    assertThat(auditoria.ultimasDeClinica(clinica))
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.CAMBIO_ESTADO_CLINICA
                    && fila.detalle().contains("Suspensión automática"));

    assertThat(suspension.suspenderVencidas()).isZero();
    assertThat(estado(clinica)).isEqualTo("SUSPENDIDA");
  }

  @Test
  void una_clinica_sin_pagos_no_se_suspende_sola() {
    long clinica = clinica("Recién dada de alta", null);

    suspension.suspenderVencidas();

    assertThat(estado(clinica)).isEqualTo("ACTIVA");
  }

  @Test
  void una_vigencia_futura_no_se_suspende() {
    long clinica = clinica("Al día", LocalDate.now(ZoneOffset.UTC).plusDays(30));

    suspension.suspenderVencidas();

    assertThat(estado(clinica)).isEqualTo("ACTIVA");
  }

  @Test
  void una_clinica_dada_de_baja_no_se_suspende() {
    long clinica = clinica("De baja", LocalDate.now(ZoneOffset.UTC).minusDays(10));
    jdbc.update("UPDATE catalogo.clinica SET estado = 'BAJA' WHERE id = ?", clinica);

    suspension.suspenderVencidas();

    assertThat(estado(clinica)).isEqualTo("BAJA");
  }

  @Test
  void la_situacion_distingue_vigente_gracia_y_vencida() {
    LocalDate hoy = LocalDate.of(2026, 12, 5);
    Clock reloj = Clock.fixed(Instant.parse("2026-12-05T10:00:00Z"), ZoneOffset.UTC);
    VigenciaDePlan conReloj = new VigenciaDePlan(pagos, new PlanesProperties(3, null), reloj);

    long enGracia = clinica("Situación gracia", hoy.minusDays(2));
    long vencida = clinica("Situación vencida", hoy.minusDays(4));
    long vigente = clinica("Situación vigente", hoy.plusDays(10));
    long sinPagos = clinica("Situación sin pagos", null);

    assertThat(conReloj.situacion(enGracia).enGracia()).isTrue();
    assertThat(conReloj.situacion(enGracia).diasRestantes()).isEqualTo(-2);
    assertThat(conReloj.situacion(vencida).enGracia()).isFalse();
    assertThat(conReloj.situacion(vencida).vencida()).isTrue();
    assertThat(conReloj.situacion(vigente).diasRestantes()).isEqualTo(10);
    assertThat(conReloj.situacion(sinPagos).hayVigencia()).isFalse();
  }
}
