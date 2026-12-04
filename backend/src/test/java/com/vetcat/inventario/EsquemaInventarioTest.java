package com.vetcat.inventario;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Restricciones e aislamiento del esquema tenant de inventario. */
@Testcontainers
class EsquemaInventarioTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final String CLINICA_A = "clinica_inventario_a";
  private static final String CLINICA_B = "clinica_inventario_b";

  @BeforeAll
  static void migraDosClinicas() throws SQLException {
    try (Connection c = conexion();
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
    for (String esquema : new String[] {CLINICA_A, CLINICA_B}) {
      Flyway.configure()
          .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
          .schemas(esquema, "ext")
          .defaultSchema(esquema)
          .locations("filesystem:../database/migrations/tenant")
          .load()
          .migrate();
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

  private static void producto(String esquema, long id, String unidad) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".inventario_producto (concepto_id, unidad) VALUES ("
            + id
            + ", '"
            + unidad
            + "')");
  }

  @Test
  void restante_no_puede_ser_negativo_y_los_movimientos_son_inmutables() throws SQLException {
    producto(CLINICA_A, 1, "pieza");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (1, 2, 1, gen_random_uuid())");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + CLINICA_A + ".entrada_inventario SET restante = -1 WHERE id = 1"))
        .hasMessageContaining("entrada_inventario_restante_valido");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)"
            + " VALUES (1, 'AJUSTE', 1, 1, gen_random_uuid(), 'inventario inicial')");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id)"
                        + " VALUES (1, 'AJUSTE', -1, 0, gen_random_uuid())"))
        .hasMessageContaining("movimiento_inventario_ajuste_con_motivo");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + CLINICA_A + ".movimiento_inventario SET saldo = 2 WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(
            () -> ejecuta("DELETE FROM " + CLINICA_A + ".movimiento_inventario WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(() -> ejecuta("TRUNCATE " + CLINICA_A + ".movimiento_inventario"))
        .hasMessageContaining("inmutable");
  }

  @Test
  void dos_esquemas_de_clinica_no_comparten_productos_ni_entradas() throws SQLException {
    producto(CLINICA_A, 22, "caja");
    producto(CLINICA_B, 22, "frasco");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (22, 3, 3, gen_random_uuid())");

    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_A + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("caja");
    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_B + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("frasco");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_A + ".entrada_inventario"))
        .isEqualTo("1");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_B + ".entrada_inventario"))
        .isEqualTo("0");
    ejecuta(
        "UPDATE "
            + CLINICA_A
            + ".inventario_producto SET unidad = 'paquete' WHERE concepto_id = 22");
    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_B + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("frasco");
  }
}
