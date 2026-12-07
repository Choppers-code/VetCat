package com.vetcat.configuracion;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Datos generales de la clínica (CON-001): solo el clinica_admin y solo la suya. */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class DatosClinicaHttpTest {

  private static final String RUTA = "/api/v1/clinica/datos";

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

  private static ClinicaResponse norte;
  private static ClinicaResponse sur;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  @BeforeEach
  void preparaDosClinicas() {
    if (norte == null) {
      norte = aprovisionamiento.aprovisionar(alta("Clínica Norte", "norte@vetcat.dev"));
      sur = aprovisionamiento.aprovisionar(alta("Clínica Sur", "sur@vetcat.dev"));
    }
  }

  private String como(String rol, ClinicaResponse clinica) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  @Test
  void edita_los_datos_generales_sin_tocar_la_zona_horaria() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre":"Norte Centro","direccion":"Calle 1","telefono":"5511111111",
                     "correo":"hola@norte.dev","horarioAtencion":"Lunes a viernes, 9 a 18"}""")
                .header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Norte Centro"))
        .andExpect(jsonPath("$.data.direccion").value("Calle 1"))
        .andExpect(jsonPath("$.data.horarioAtencion").value("Lunes a viernes, 9 a 18"))
        .andExpect(jsonPath("$.data.zonaHoraria").value("America/Mexico_City"));

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Norte Centro"))
        .andExpect(jsonPath("$.data.zonaHoraria").value("America/Mexico_City"));
  }

  @Test
  void cada_admin_edita_solo_su_clinica() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Sur Editada\"}")
                .header("Authorization", como("clinica_admin", sur)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Sur Editada"));

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Clínica Norte"));
  }

  @Test
  void el_nombre_es_obligatorio() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"  \"}")
                .header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void el_resto_del_personal_y_el_cliente_no_entran() throws Exception {
    for (String rol : List.of("veterinario", "recepcionista", "cliente")) {
      mockMvc
          .perform(get(RUTA).header("Authorization", como(rol, norte)))
          .andExpect(status().isForbidden());
    }
  }

  @Test
  void sin_token_responde_401() throws Exception {
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
  }
}
