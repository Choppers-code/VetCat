package com.vetcat.facturacion;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Catálogo de conceptos de caja (FAC-001): rol, función del plan y nombre único. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class ConceptosHttpTest {

  private static final String RUTA = "/api/v1/conceptos";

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

  private static ClinicaResponse conVentas;
  private static ClinicaResponse sinVentas;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;

  @BeforeEach
  void preparaClinicas() {
    if (conVentas == null) {
      conVentas =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Caja",
                  "caja@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "caja@vetcat.dev"));
      sinVentas =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Sin caja",
                  "sincaja@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "sincaja@vetcat.dev"));
      Long plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con ventas') RETURNING id", Long.class);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, 'ventas')", plan);
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, conVentas.id());
    }
    jdbc.execute("TRUNCATE " + conVentas.esquema() + ".concepto RESTART IDENTITY CASCADE");
  }

  private String como(String rol, ClinicaResponse clinica) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  private static String cuerpo(String nombre, String precio) {
    return """
        {"nombre":"%s","tipo":"SERVICIO","precio":%s}"""
        .formatted(nombre, precio);
  }

  @Test
  void crea_lista_y_edita_un_concepto() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("Consulta", "250.00"))
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.nombre").value("Consulta"))
        .andExpect(jsonPath("$.data.activo").value(true));

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));

    mockMvc
        .perform(
            put(RUTA + "/1")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"Consulta\",\"tipo\":\"SERVICIO\",\"precio\":300,"
                        + "\"activo\":false}")
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.precio").value(300))
        .andExpect(jsonPath("$.data.activo").value(false));

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(jsonPath("$.data.length()").value(0));
    mockMvc
        .perform(
            get(RUTA)
                .param("incluirInactivos", "true")
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(jsonPath("$.data.length()").value(1));
  }

  @Test
  void editar_sin_activo_conserva_el_estado_desactivado() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"Rayos\",\"tipo\":\"SERVICIO\",\"precio\":100,"
                        + "\"activo\":false}")
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isCreated());

    mockMvc
        .perform(
            put(RUTA + "/1")
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("Rayos", "120"))
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.precio").value(120))
        .andExpect(jsonPath("$.data.activo").value(false));
  }

  @Test
  void el_precio_no_admite_mas_de_dos_decimales() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("Consulta", "10.999"))
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void el_nombre_no_se_repite_aunque_cambie_la_capitalizacion() throws Exception {
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("Consulta", "100"))
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isCreated());

    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("consulta", "100"))
                .header("Authorization", como("clinica_admin", conVentas)))
        .andExpect(status().isConflict());
  }

  @Test
  void sin_la_funcion_ventas_no_hay_caja() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", sinVentas)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void la_recepcion_consulta_el_catalogo_pero_no_lo_mantiene() throws Exception {
    mockMvc
        .perform(get(RUTA).header("Authorization", como("recepcionista", conVentas)))
        .andExpect(status().isOk());
    mockMvc
        .perform(
            post(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo("Consulta", "100"))
                .header("Authorization", como("recepcionista", conVentas)))
        .andExpect(status().isForbidden());
    for (String rol : List.of("veterinario", "cliente")) {
      mockMvc
          .perform(get(RUTA).header("Authorization", como(rol, conVentas)))
          .andExpect(status().isForbidden());
    }
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
  }
}
