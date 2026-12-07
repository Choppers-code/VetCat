package com.vetcat.vacunas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.plataforma.repository.MigracionTenantRepository;
import com.vetcat.plataforma.service.MigradorTenant;
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Restricciones e aislamiento del esquema tenant de vacunas. */
@Testcontainers
class EsquemaVacunasTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static HikariDataSource pool;
  private static String CLINICA_A;
  private static String CLINICA_B;

  @BeforeAll
  static void migraDosClinicas() throws SQLException {
    HikariConfig config = new HikariConfig();
    config.setJdbcUrl(POSTGRES.getJdbcUrl());
    config.setUsername(POSTGRES.getUsername());
    config.setPassword(POSTGRES.getPassword());
    pool = new HikariDataSource(config);
    ejecuta("CREATE SCHEMA catalogo");
    Flyway.configure()
        .dataSource(pool)
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();
    var estados = new MigracionTenantRepository(pool);
    var migrador = new MigradorTenant(pool, estados, "filesystem:../database/migrations/tenant");
    CLINICA_A = registraClinica(estados, migrador, "Vacunas A");
    CLINICA_B = registraClinica(estados, migrador, "Vacunas B");
  }

  @AfterAll
  static void cierraElPool() {
    pool.close();
  }

  private static String registraClinica(
      MigracionTenantRepository estados, MigradorTenant migrador, String nombre)
      throws SQLException {
    String esquema =
        consulta(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES ('"
                + nombre
                + "', 'UTC') RETURNING esquema");
    estados.registrarPendiente(esquema);
    migrador.aplicar(esquema);
    return esquema;
  }

  @BeforeEach
  void limpiaAmbosEsquemas() throws SQLException {
    for (String esquema : new String[] {CLINICA_A, CLINICA_B}) {
      ejecuta(
          "TRUNCATE "
              + esquema
              + ".vacuna_aplicada_version, "
              + esquema
              + ".vacuna_aplicada, "
              + esquema
              + ".vacuna_catalogo, "
              + esquema
              + ".mascota, "
              + esquema
              + ".propietario, "
              + esquema
              + ".concepto RESTART IDENTITY CASCADE");
    }
  }

  private static Connection conexion() throws SQLException {
    return DriverManager.getConnection(
        POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword());
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String consulta(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        var rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }

  private static void vacuna(String esquema, String nombre) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".vacuna_catalogo (nombre, especie, intervalo_dias) VALUES ('"
            + nombre
            + "', 'PERRO', 365)");
  }

  private static void mascota(String esquema) throws SQLException {
    ejecuta("INSERT INTO " + esquema + ".propietario (nombre, telefono) VALUES ('Ana', '551234')");
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'PERRO')");
  }

  private static void aplicacion(String esquema) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".vacuna_aplicada"
            + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
            + " proxima_dosis, intervalo_dias, veterinario_id)"
            + " VALUES (1, 1, DATE '2026-01-01', DATE '2027-01-01', DATE '2027-01-01', 365, 1)");
  }

  @Test
  void catalogo_rechaza_nombre_especie_e_intervalo_invalidos_y_concepto_de_otro_tenant()
      throws SQLException {
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_catalogo (nombre, especie, intervalo_dias)"
                        + " VALUES ('  ', 'PERRO', 365)"))
        .hasMessageContaining("vacuna_catalogo_nombre_no_vacio");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_catalogo (nombre, especie, intervalo_dias)"
                        + " VALUES ('Rabia', 'DRAGON', 365)"))
        .hasMessageContaining("vacuna_catalogo_especie_valida");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_catalogo (nombre, especie, intervalo_dias)"
                        + " VALUES ('Rabia', 'PERRO', 0)"))
        .hasMessageContaining("vacuna_catalogo_intervalo_positivo");

    ejecuta(
        "INSERT INTO "
            + CLINICA_B
            + ".concepto (nombre, tipo, precio) VALUES ('Vacuna ligada', 'PRODUCTO', 10)");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_catalogo (nombre, especie, intervalo_dias, concepto_id)"
                        + " VALUES ('Rabia', 'PERRO', 365, 1)"))
        .hasMessageContaining("vacuna_catalogo_concepto_fk");
  }

  @Test
  void aplicacion_exige_mascota_vacuna_y_fechas_validas() throws SQLException {
    mascota(CLINICA_A);
    vacuna(CLINICA_A, "Rabia");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_aplicada"
                        + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
                        + " proxima_dosis, intervalo_dias, veterinario_id)"
                        + " VALUES (2, 1, DATE '2026-01-01', DATE '2027-01-01',"
                        + " DATE '2027-01-01', 365, 1)"))
        .hasMessageContaining("vacuna_aplicada_mascota_fk");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_aplicada"
                        + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
                        + " proxima_dosis, intervalo_dias, veterinario_id)"
                        + " VALUES (1, 2, DATE '2026-01-01', DATE '2027-01-01',"
                        + " DATE '2027-01-01', 365, 1)"))
        .hasMessageContaining("vacuna_aplicada_vacuna_fk");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_aplicada"
                        + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
                        + " proxima_dosis, proxima_dosis_ajustada, intervalo_dias, veterinario_id)"
                        + " VALUES (1, 1, DATE '2026-01-01', DATE '2027-01-01',"
                        + " DATE '2026-01-01', true, 365, 1)"))
        .hasMessageContaining("vacuna_aplicada_proxima_dosis_posterior");
  }

  @Test
  void dos_esquemas_aislan_catalogos_mascotas_y_aplicaciones() throws SQLException {
    mascota(CLINICA_A);
    mascota(CLINICA_B);
    vacuna(CLINICA_A, "Rabia A");
    vacuna(CLINICA_B, "Rabia B");
    vacuna(CLINICA_B, "Otra vacuna B");
    aplicacion(CLINICA_A);
    aplicacion(CLINICA_B);

    assertThat(consulta("SELECT nombre FROM " + CLINICA_A + ".vacuna_catalogo WHERE id = 1"))
        .isEqualTo("Rabia A");
    assertThat(consulta("SELECT nombre FROM " + CLINICA_B + ".vacuna_catalogo WHERE id = 1"))
        .isEqualTo("Rabia B");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_A + ".vacuna_aplicada")).isEqualTo("1");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_B + ".vacuna_aplicada")).isEqualTo("1");

    ejecuta(
        "UPDATE " + CLINICA_A + ".vacuna_catalogo SET nombre = 'Actualizada en A' WHERE id = 1");
    ejecuta("DELETE FROM " + CLINICA_A + ".vacuna_aplicada WHERE id = 1");
    assertThat(consulta("SELECT nombre FROM " + CLINICA_B + ".vacuna_catalogo WHERE id = 1"))
        .isEqualTo("Rabia B");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_B + ".vacuna_aplicada")).isEqualTo("1");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_aplicada"
                        + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
                        + " proxima_dosis, intervalo_dias, veterinario_id)"
                        + " VALUES (1, 2, DATE '2026-01-01', DATE '2027-01-01',"
                        + " DATE '2027-01-01', 365, 1)"))
        .hasMessageContaining("vacuna_aplicada_vacuna_fk");
  }

  @Test
  void la_proxima_dosis_calculada_debe_ser_la_fecha_mas_el_intervalo_guardado()
      throws SQLException {
    mascota(CLINICA_A);
    vacuna(CLINICA_A, "Rabia");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".vacuna_aplicada"
                        + " (mascota_id, vacuna_id, fecha_aplicacion, proxima_dosis_calculada,"
                        + " proxima_dosis, intervalo_dias, veterinario_id)"
                        + " VALUES (1, 1, DATE '2026-01-01', DATE '2027-01-01',"
                        + " DATE '2027-01-01', 30, 1)"))
        .hasMessageContaining("vacuna_aplicada_calculo_coherente");
  }

  @Test
  void las_versiones_de_una_aplicacion_no_se_modifican_ni_se_borran() throws SQLException {
    mascota(CLINICA_A);
    vacuna(CLINICA_A, "Rabia");
    aplicacion(CLINICA_A);
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".vacuna_aplicada_version"
            + " (vacuna_aplicada_id, numero, fecha_aplicacion, proxima_dosis_calculada,"
            + " proxima_dosis, proxima_dosis_ajustada, intervalo_dias, veterinario_id,"
            + " autor_keycloak_id)"
            + " VALUES (1, 1, DATE '2026-01-01', DATE '2027-01-01', DATE '2027-01-01',"
            + " false, 365, 1, 'c2d10b20-c7c6-4f82-bf11-000000000001')");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE "
                        + CLINICA_A
                        + ".vacuna_aplicada_version SET lote = 'otro' WHERE numero = 1"))
        .hasMessageContaining("inmutables");
    assertThatThrownBy(() -> ejecuta("DELETE FROM " + CLINICA_A + ".vacuna_aplicada_version"))
        .hasMessageContaining("inmutables");
  }
}
