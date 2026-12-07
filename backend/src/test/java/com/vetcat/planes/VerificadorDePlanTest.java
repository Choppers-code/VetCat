package com.vetcat.planes;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.planes.service.FuncionNoDisponibleException;
import com.vetcat.planes.service.LimiteDePlanException;
import com.vetcat.planes.service.VerificadorDePlan;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Verificación de funciones y límites contra el catálogo real: dependencias, ausencia de caché y
 * límites que cambian entre peticiones (PLA-003 y PLA-004).
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
class VerificadorDePlanTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  @DynamicPropertySource
  static void conexion(DynamicPropertyRegistry registro) {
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
  }

  @Autowired VerificadorDePlan verificador;
  @Autowired ClinicaRepository clinicas;
  @Autowired JdbcTemplate jdbc;

  private long clinica;

  @BeforeEach
  void preparaClinica() {
    clinica = clinicas.save(new Clinica("Clínica de prueba", "UTC")).getId();
  }

  private long plan(String... funciones) {
    Long plan =
        jdbc.queryForObject(
            "INSERT INTO catalogo.plan (nombre) VALUES (?) RETURNING id",
            Long.class,
            "Plan " + System.nanoTime());
    for (String funcion : funciones) {
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, ?)", plan, funcion);
    }
    return plan;
  }

  private void asigna(long plan) {
    jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica);
  }

  private void limite(long plan, String recurso, int maximo) {
    jdbc.update(
        "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo) VALUES (?, ?, ?)",
        plan,
        recurso,
        maximo);
  }

  @Test
  void acepta_una_funcion_incluida() {
    asigna(plan("ventas"));

    assertThatCode(() -> verificador.exigirFuncion(clinica, "ventas")).doesNotThrowAnyException();
  }

  @Test
  void rechaza_una_funcion_no_incluida() {
    long plan = plan("ventas");
    asigna(plan);

    assertThatThrownBy(() -> verificador.exigirFuncion(clinica, "inventario"))
        .isInstanceOf(FuncionNoDisponibleException.class)
        .hasMessageContaining("inventario")
        .hasMessageContaining("Plan ");
  }

  @Test
  void apagar_ventas_apaga_turno_caja_e_inventario_en_la_siguiente_peticion() {
    long plan = plan("ventas", "turno_caja", "inventario");
    asigna(plan);
    assertThatCode(() -> verificador.exigirFuncion(clinica, "turno_caja"))
        .doesNotThrowAnyException();
    assertThatCode(() -> verificador.exigirFuncion(clinica, "inventario"))
        .doesNotThrowAnyException();

    jdbc.update("DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'ventas'", plan);

    assertThatThrownBy(() -> verificador.exigirFuncion(clinica, "turno_caja"))
        .isInstanceOf(FuncionNoDisponibleException.class)
        .hasMessageContaining("requiere ventas");
    assertThatThrownBy(() -> verificador.exigirFuncion(clinica, "inventario"))
        .isInstanceOf(FuncionNoDisponibleException.class)
        .hasMessageContaining("requiere ventas");
  }

  @Test
  void sin_plan_no_hay_funciones() {
    assertThatThrownBy(() -> verificador.exigirFuncion(clinica, "ventas"))
        .isInstanceOf(FuncionNoDisponibleException.class)
        .hasMessageContaining("no tiene un plan");
  }

  @Test
  void el_limite_se_lee_en_cada_peticion() {
    long plan = plan();
    limite(plan, "mascotas", 3);
    asigna(plan);

    assertThatCode(() -> verificador.exigirLimite(clinica, "mascotas", 2))
        .doesNotThrowAnyException();
    assertThatThrownBy(() -> verificador.exigirLimite(clinica, "mascotas", 3))
        .isInstanceOf(LimiteDePlanException.class)
        .hasMessageContaining("3 mascotas")
        .hasMessageContaining("Plan ");

    jdbc.update(
        "UPDATE catalogo.plan_limite SET maximo = 4 WHERE plan_id = ? AND recurso = 'mascotas'",
        plan);

    assertThatCode(() -> verificador.exigirLimite(clinica, "mascotas", 3))
        .doesNotThrowAnyException();
  }

  @Test
  void sin_plan_no_limita() {
    assertThatCode(() -> verificador.exigirLimite(clinica, "mascotas", 100))
        .doesNotThrowAnyException();
  }
}
