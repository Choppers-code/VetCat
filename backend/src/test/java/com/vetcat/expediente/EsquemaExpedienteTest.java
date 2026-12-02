package com.vetcat.expediente;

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
 * Esquema del expediente clínico (tenant/V6): una consulta por cita, cierre coherente, peso y
 * temperatura positivos, y versiones, hijas y auditoría inmutables (EXP-001 a EXP-006).
 */
@Testcontainers
class EsquemaExpedienteTest {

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
            + ".consulta, "
            + esquema
            + ".auditoria, "
            + esquema
            + ".cita, "
            + esquema
            + ".mascota, "
            + esquema
            + ".propietario RESTART IDENTITY CASCADE");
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

  /** Un propietario, su mascota y una cita confirmada de la que nace la consulta. */
  private static void escenario() throws SQLException {
    ejecuta(
        "INSERT INTO " + esquema + ".propietario (nombre, telefono) VALUES ('Ana', '5512345678')");
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'PERRO')");
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".cita (mascota_id, veterinario_id, tipo, direccion, inicio, fin, estado)"
            + " VALUES (1, 1, 'DOMICILIO', 'Calle 1', now(), now() + interval '30 minutes',"
            + " 'CONFIRMADA')");
  }

  private static void consulta(Long cita) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".consulta (mascota_id, cita_id, veterinario_keycloak_id)"
            + " VALUES (1, "
            + (cita == null ? "NULL" : cita)
            + ", gen_random_uuid())");
  }

  private static void version(int numero) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".consulta_version (consulta_id, numero, autor_keycloak_id, motivo)"
            + " VALUES (1, "
            + numero
            + ", gen_random_uuid(), 'Revisión')");
  }

  private static void hija(String tabla, String columnas, String valores) throws SQLException {
    ejecuta(
        "INSERT INTO " + esquema + "." + tabla + " (" + columnas + ") VALUES (" + valores + ")");
  }

  private static void receta(String orden, String dosis) throws SQLException {
    hija(
        "receta_medicamento",
        "version_id, orden, nombre, dosis, frecuencia, duracion",
        "1, " + orden + ", 'Amoxicilina', '" + dosis + "', 'Cada 12 horas', '7 días'");
  }

  @Test
  void una_cita_admite_una_sola_consulta_y_las_sin_cita_no_chocan() throws SQLException {
    escenario();

    consulta(1L);
    assertThatThrownBy(() -> consulta(1L)).hasMessageContaining("consulta_cita_unica");

    consulta(null);
    consulta(null);
    assertThat(texto("SELECT count(*) FROM " + esquema + ".consulta")).isEqualTo("3");
  }

  @Test
  void el_cierre_exige_la_fecha_y_la_consulta_cerrada_no_se_reabre() throws SQLException {
    escenario();
    consulta(null);

    assertThatThrownBy(() -> ejecuta("UPDATE " + esquema + ".consulta SET estado = 'CERRADA'"))
        .hasMessageContaining("consulta_cierre_coherente");

    ejecuta("UPDATE " + esquema + ".consulta SET estado = 'CERRADA', cerrada_en = now()");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + esquema + ".consulta SET estado = 'ABIERTA', cerrada_en = NULL"))
        .hasMessageContaining("no se modifica ni se reabre");
    assertThatThrownBy(() -> ejecuta("UPDATE " + esquema + ".consulta SET estado = 'ABIERTA'"))
        .hasMessageContaining("no se modifica ni se reabre");
  }

  @Test
  void la_consulta_no_cambia_de_mascota_cita_veterinario_ni_fecha_de_apertura()
      throws SQLException {
    escenario();
    consulta(1L);

    assertThatThrownBy(
            () -> ejecuta("UPDATE " + esquema + ".consulta SET cita_id = NULL WHERE id = 1"))
        .hasMessageContaining("no cambia de mascota");
    assertThatThrownBy(
            () -> ejecuta("UPDATE " + esquema + ".consulta SET mascota_id = 2 WHERE id = 1"))
        .hasMessageContaining("no cambia de mascota");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE "
                        + esquema
                        + ".consulta SET veterinario_keycloak_id = gen_random_uuid() WHERE id = 1"))
        .hasMessageContaining("no cambia de mascota");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE "
                        + esquema
                        + ".consulta SET abierta_en = now() - interval '1 day' WHERE id = 1"))
        .hasMessageContaining("no cambia de mascota");
  }

  @Test
  void el_peso_y_la_temperatura_deben_ser_positivos() throws SQLException {
    escenario();
    consulta(null);
    version(1);

    assertThatThrownBy(
            () -> ejecuta("UPDATE " + esquema + ".consulta_version SET peso_kg = 0 WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + esquema
                        + ".consulta_version (consulta_id, numero, autor_keycloak_id, peso_kg)"
                        + " VALUES (1, 2, gen_random_uuid(), 0)"))
        .hasMessageContaining("consulta_version_peso_positivo");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + esquema
                        + ".consulta_version (consulta_id, numero, autor_keycloak_id, temperatura_c)"
                        + " VALUES (1, 3, gen_random_uuid(), 0)"))
        .hasMessageContaining("consulta_version_temperatura_positiva");
  }

  @Test
  void una_version_no_se_modifica_ni_se_borra() throws SQLException {
    escenario();
    consulta(null);
    version(1);
    version(2);

    assertThat(texto("SELECT count(*) FROM " + esquema + ".consulta_version")).isEqualTo("2");

    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + esquema + ".consulta_version SET motivo = 'Otra' WHERE numero = 1"))
        .hasMessageContaining("inmutable")
        .hasMessageContaining("consulta_version");
    assertThatThrownBy(
            () -> ejecuta("DELETE FROM " + esquema + ".consulta_version WHERE numero = 1"))
        .hasMessageContaining("inmutable");

    assertThatThrownBy(() -> version(1)).hasMessageContaining("consulta_version_numero_unico");
    assertThatThrownBy(() -> version(0)).hasMessageContaining("consulta_version_numero_positivo");
  }

  @Test
  void las_tablas_hijas_son_inmutables() throws SQLException {
    escenario();
    consulta(null);
    version(1);
    hija("diagnostico", "version_id, texto", "1, 'Otitis externa'");
    hija("tratamiento", "version_id, texto", "1, 'Limpieza y gotas'");
    hija("nota", "version_id, texto", "1, 'Control en 7 días'");
    receta("1", "10 mg");

    for (String tabla : new String[] {"diagnostico", "tratamiento", "nota"}) {
      assertThatThrownBy(
              () ->
                  ejecuta(
                      "UPDATE " + esquema + "." + tabla + " SET texto = 'Cambiado' WHERE id = 1"))
          .hasMessageContaining("inmutable")
          .hasMessageContaining(tabla);
      assertThatThrownBy(() -> ejecuta("DELETE FROM " + esquema + "." + tabla + " WHERE id = 1"))
          .hasMessageContaining("inmutable");
    }

    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + esquema + ".receta_medicamento SET dosis = '20 mg' WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(() -> ejecuta("DELETE FROM " + esquema + ".receta_medicamento"))
        .hasMessageContaining("inmutable");
  }

  @Test
  void el_texto_de_las_hijas_y_la_receta_no_pueden_quedar_vacios() throws SQLException {
    escenario();
    consulta(null);
    version(1);

    assertThatThrownBy(() -> hija("diagnostico", "version_id, texto", "1, '   '"))
        .hasMessageContaining("diagnostico_texto_no_vacio");
    assertThatThrownBy(() -> hija("tratamiento", "version_id, texto", "1, ''"))
        .hasMessageContaining("tratamiento_texto_no_vacio");
    assertThatThrownBy(() -> hija("nota", "version_id, texto", "1, ''"))
        .hasMessageContaining("nota_texto_no_vacio");
    assertThatThrownBy(() -> receta("1", "  ")).hasMessageContaining("dosis_no_vacia");
    assertThatThrownBy(() -> receta("0", "10 mg"))
        .hasMessageContaining("receta_medicamento_orden_positivo");
    receta("1", "10 mg");
    assertThatThrownBy(() -> receta("1", "20 mg"))
        .hasMessageContaining("receta_medicamento_orden_unico");
  }

  @Test
  void la_auditoria_solo_se_inserta() throws SQLException {
    escenario();
    hija(
        "auditoria",
        "actor_keycloak_id, accion, entidad, entidad_id",
        "gen_random_uuid(), 'LECTURA', 'consulta', 1");

    assertThat(texto("SELECT count(*) FROM " + esquema + ".auditoria")).isEqualTo("1");

    assertThatThrownBy(
            () -> ejecuta("UPDATE " + esquema + ".auditoria SET accion = 'OTRA' WHERE id = 1"))
        .hasMessageContaining("inmutable")
        .hasMessageContaining("auditoria");
    assertThatThrownBy(() -> ejecuta("DELETE FROM " + esquema + ".auditoria"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(
            () ->
                hija(
                    "auditoria",
                    "actor_keycloak_id, accion, entidad, entidad_id",
                    "gen_random_uuid(), ' ', 'consulta', 1"))
        .hasMessageContaining("auditoria_accion_no_vacia");
  }

  @Test
  void una_consulta_no_se_borra() throws SQLException {
    escenario();
    consulta(null);

    assertThatThrownBy(() -> ejecuta("DELETE FROM " + esquema + ".consulta WHERE id = 1"))
        .hasMessageContaining("inmutable")
        .hasMessageContaining("consulta");
  }
}
