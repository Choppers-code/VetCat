package com.vetcat.planes;

import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.security.TokenTenantService;
import com.vetcat.shared.Sobre;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * El guard de funciones de punta a punta: una clave sin la función responde 422 con el sobre y no
 * llega al controlador; con la función, la petición pasa (PLA-004).
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
@Import(PlanGuardTest.ControladorDePrueba.class)
class PlanGuardTest {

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

  @RestController
  @RequestMapping("/api/v1/prueba-plan")
  static class ControladorDePrueba {

    @GetMapping("/ventas")
    @RequiereFuncion("ventas")
    Sobre<String> ventas() {
      return Sobre.ok("ok");
    }
  }

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired ClinicaRepository clinicas;
  @Autowired JdbcTemplate jdbc;

  private long clinica;

  @BeforeEach
  void preparaClinica() {
    clinica = clinicas.save(new Clinica("Clínica de prueba", "UTC")).getId();
  }

  private void asignaPlan(boolean conVentas) {
    Long plan =
        jdbc.queryForObject(
            "INSERT INTO catalogo.plan (nombre) VALUES (?) RETURNING id",
            Long.class,
            "Plan " + System.nanoTime());
    if (conVentas) {
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'ventas')", plan);
    }
    jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica);
  }

  private String token() {
    return "Bearer " + tokens.emitir("usuario-1", clinica, List.of("veterinario"));
  }

  @Test
  void sin_la_funcion_responde_422_con_el_sobre_y_no_ejecuta_el_controlador() throws Exception {
    asignaPlan(false);

    mockMvc
        .perform(get("/api/v1/prueba-plan/ventas").header("Authorization", token()))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").doesNotExist())
        .andExpect(jsonPath("$.message", containsString("ventas")));
  }

  @Test
  void con_la_funcion_la_peticion_pasa() throws Exception {
    asignaPlan(true);

    mockMvc
        .perform(get("/api/v1/prueba-plan/ventas").header("Authorization", token()))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data").value("ok"));
  }

  @Test
  void sin_plan_falla_cerrado() throws Exception {
    mockMvc
        .perform(get("/api/v1/prueba-plan/ventas").header("Authorization", token()))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.message", containsString("no tiene un plan")));
  }
}
