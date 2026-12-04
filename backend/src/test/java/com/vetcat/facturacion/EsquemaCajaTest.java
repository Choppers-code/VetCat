package com.vetcat.facturacion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.plataforma.repository.MigracionTenantRepository;
import com.vetcat.plataforma.service.MigradorTenant;
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.Connection;
import java.sql.ResultSet;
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

/**
 * Esquema de caja (tenant/V23): folio, ticket emitido inmutable y turno único (FAC-001 a FAC-010).
 */
@Testcontainers
class EsquemaCajaTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static HikariDataSource pool;
  private static String esquema;

  @BeforeAll
  static void migraElCatalogoYUnaClinica() throws SQLException {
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
    esquema =
        texto(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES ('X', 'UTC') RETURNING esquema");
    estados.registrarPendiente(esquema);
    new MigradorTenant(pool, estados, "filesystem:../database/migrations/tenant").aplicar(esquema);
  }

  @AfterAll
  static void cierraElPool() {
    pool.close();
  }

  @BeforeEach
  void limpia() throws SQLException {
    ejecuta(
        "TRUNCATE "
            + esquema
            + ".pago, "
            + esquema
            + ".linea_ticket, "
            + esquema
            + ".ticket, "
            + esquema
            + ".concepto, "
            + esquema
            + ".turno_caja"
            + " RESTART IDENTITY CASCADE");
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = pool.getConnection();
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String texto(String sql) throws SQLException {
    try (Connection c = pool.getConnection();
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }

  private static long concepto(String tipo, String precio) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".concepto (nombre, tipo, precio) VALUES ('Consulta', '"
            + tipo
            + "', "
            + precio
            + ")");
    return Long.parseLong(texto("SELECT id FROM " + esquema + ".concepto"));
  }

  private static void ticket(String estado, Long folio) throws SQLException {
    String folioSql = folio == null ? "NULL" : folio.toString();
    String emitido = folio == null ? "NULL" : "now()";
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".ticket (folio, estado, emitido_en) VALUES ("
            + folioSql
            + ", '"
            + estado
            + "', "
            + emitido
            + ")");
  }

  @Test
  void el_concepto_no_admite_precio_negativo_ni_tipo_inventado() throws SQLException {
    assertThatThrownBy(() -> concepto("SERVICIO", "-1"))
        .hasMessageContaining("concepto_precio_no_negativo");
    assertThatThrownBy(() -> concepto("REGALO", "0")).hasMessageContaining("concepto_tipo_valido");
    assertThat(concepto("PRODUCTO", "10.50")).isPositive();
  }

  @Test
  void el_borrador_no_tiene_folio_y_el_emitido_si() throws SQLException {
    ticket("BORRADOR", null);
    ticket("PAGADO", 1L);

    assertThatThrownBy(() -> ticket("BORRADOR", 2L)).hasMessageContaining("ticket_folio_coherente");
    assertThatThrownBy(() -> ticket("PAGADO", null)).hasMessageContaining("ticket_folio_coherente");
    assertThatThrownBy(() -> ticket("PAGADO", 1L)).hasMessageContaining("ticket_folio_unico");
  }

  @Test
  void el_ticket_emitido_no_se_edita_y_solo_se_cancela() throws SQLException {
    ticket("BORRADOR", null);
    ejecuta(
        "UPDATE "
            + esquema
            + ".ticket SET estado = 'PAGADO', folio = 1, emitido_en = now()"
            + ", total = 100 WHERE id = 1");

    assertThatThrownBy(() -> ejecuta("UPDATE " + esquema + ".ticket SET total = 200 WHERE id = 1"))
        .hasMessageContaining("no se edita");
    assertThatThrownBy(
            () -> ejecuta("UPDATE " + esquema + ".ticket SET estado = 'BORRADOR' WHERE id = 1"))
        .hasMessageContaining("solo se cancela");

    ejecuta(
        "UPDATE "
            + esquema
            + ".ticket SET estado = 'CANCELADO', cancelado_en = now(),"
            + " cancelado_por = gen_random_uuid(), motivo_cancelacion = 'Error' WHERE id = 1");
    assertThat(texto("SELECT estado FROM " + esquema + ".ticket")).isEqualTo("CANCELADO");
  }

  @Test
  void las_lineas_solo_cambian_en_borrador() throws SQLException {
    long concepto = concepto("SERVICIO", "100");
    ticket("BORRADOR", null);
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".linea_ticket (ticket_id, concepto_id, nombre, cantidad,"
            + " precio_unitario, subtotal) VALUES (1, "
            + concepto
            + ", 'Consulta', 1, 100, 100)");
    ejecuta(
        "UPDATE "
            + esquema
            + ".ticket SET estado = 'PAGADO', folio = 1, emitido_en = now()"
            + " WHERE id = 1");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + esquema
                        + ".linea_ticket (ticket_id, concepto_id, nombre,"
                        + " cantidad, precio_unitario, subtotal)"
                        + " VALUES (1, "
                        + concepto
                        + ", 'Otra', 1, 100, 100)"))
        .hasMessageContaining("no cambian");
    assertThatThrownBy(() -> ejecuta("DELETE FROM " + esquema + ".linea_ticket"))
        .hasMessageContaining("no cambian");
  }

  @Test
  void solo_hay_un_turno_abierto() throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".turno_caja (abierto_por, fondo) VALUES (gen_random_uuid(), 0)");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + esquema
                        + ".turno_caja (abierto_por, fondo)"
                        + " VALUES (gen_random_uuid(), 0)"))
        .hasMessageContaining("turno_caja_uno_abierto");
  }
}
