package com.vetcat.planes;

import static org.hamcrest.Matchers.hasItem;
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
import java.time.Clock;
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
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Plan de la propia clínica (PLA-005 y PLA-007): nombre, funciones, vigencia y uso frente a cada
 * límite; solo lectura y solo el clinica_admin.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class PlanDeLaClinicaHttpTest {

  private static final String RUTA = "/api/v1/clinica/plan";
  private static final String PLAN = "Plan consultable";

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  /** Las pruebas no dependen de Keycloak. */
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

  private static ClinicaResponse conPlan;
  private static ClinicaResponse sinPlan;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;

  /** El mismo reloj que usa la vigencia en producción; nunca el de la zona del equipo. */
  @Autowired Clock reloj;

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  @BeforeEach
  void preparaDosClinicas() {
    if (conPlan == null) {
      conPlan = aprovisionamiento.aprovisionar(alta("Con plan", "plan@vetcat.dev"));
      sinPlan = aprovisionamiento.aprovisionar(alta("Sin plan", "sinplan@vetcat.dev"));

      Long plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES (?) RETURNING id", Long.class, PLAN);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'ventas')", plan);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'portal_cliente')",
          plan);
      jdbc.update(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo) VALUES (?, 'mascotas', 10)",
          plan);
      jdbc.update(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo) VALUES (?, 'usuarios', 5)",
          plan);
      jdbc.update(
          "INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo) VALUES (?, 'veterinarios', 1)",
          plan);
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, conPlan.id());
    }
    jdbc.update("DELETE FROM catalogo.pago_plan WHERE clinica_id = ?", conPlan.id());
    LocalDate hoy = LocalDate.now(reloj);
    jdbc.update(
        "INSERT INTO catalogo.pago_plan (clinica_id, monto, periodo_desde, periodo_hasta, autor)"
            + " VALUES (?, 100.00, ?, ?, 'prueba')",
        conPlan.id(),
        hoy.minusMonths(1),
        hoy.plusMonths(1));
  }

  private String como(String rol, ClinicaResponse clinica) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  @Test
  void devuelve_el_plan_la_vigencia_y_el_uso_frente_a_cada_limite() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", conPlan)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value(PLAN))
        .andExpect(jsonPath("$.data.funciones").value(hasItem("ventas")))
        .andExpect(jsonPath("$.data.funciones").value(hasItem("portal_cliente")))
        .andExpect(jsonPath("$.data.vigencia.vencida").value(false))
        .andExpect(jsonPath("$.data.vigencia.enGracia").value(false))
        .andExpect(jsonPath("$.data.limites[0].recurso").value("mascotas"))
        .andExpect(jsonPath("$.data.limites[0].uso").value(0))
        .andExpect(jsonPath("$.data.limites[0].maximo").value(10))
        .andExpect(jsonPath("$.data.limites[1].recurso").value("usuarios"))
        .andExpect(jsonPath("$.data.limites[1].uso").value(1))
        .andExpect(jsonPath("$.data.limites[2].recurso").value("veterinarios"))
        .andExpect(jsonPath("$.data.limites[2].uso").value(0));
  }

  @Test
  void durante_la_gracia_avisa_pero_deja_trabajar() throws Exception {
    LocalDate hoy = LocalDate.now(reloj);
    jdbc.update(
        "UPDATE catalogo.pago_plan SET periodo_desde = ?, periodo_hasta = ? WHERE clinica_id = ?",
        hoy.minusDays(32),
        hoy.minusDays(2),
        conPlan.id());

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", conPlan)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.vigencia.vencida").value(true))
        .andExpect(jsonPath("$.data.vigencia.enGracia").value(true))
        .andExpect(jsonPath("$.data.vigencia.diasRestantes").value(-2));
  }

  @Test
  void una_clinica_sin_plan_no_puede_consultarlo() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", sinPlan)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void el_resto_del_personal_no_ve_el_plan() throws Exception {
    for (String rol : List.of("veterinario", "recepcionista", "cliente")) {
      mockMvc
          .perform(get(RUTA).header("Authorization", como(rol, conPlan)))
          .andExpect(status().isForbidden());
    }
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
  }
}
