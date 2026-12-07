package com.vetcat.configuracion;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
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
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Logo de la clínica (CON-010): PNG o JPG hasta 500 KB, en la base y por rol. */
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
class LogoClinicaHttpTest {

  private static final String RUTA = "/api/v1/clinica/logo";
  private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 1, 2, 3, 4};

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

  private static ClinicaResponse clinica;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;

  @BeforeEach
  void preparaLaClinica() {
    if (clinica == null) {
      clinica =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Con logo",
                  "logo@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "logo@vetcat.dev"));
    }
  }

  private String como(String rol) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  @Test
  void sube_y_devuelve_el_logo_con_su_tipo() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType("image/png")
                .content(PNG)
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true));

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(content().contentType("image/png"))
        .andExpect(content().bytes(PNG));
  }

  @Test
  void rechaza_un_tipo_que_no_es_png_ni_jpg() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType("text/plain")
                .content("hola")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void rechaza_mas_de_500_kb() throws Exception {
    byte[] grande = new byte[512_001];

    mockMvc
        .perform(
            put(RUTA)
                .contentType("image/jpeg")
                .content(grande)
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
  }

  @Test
  void quitar_el_logo_lo_deja_sin_logo() throws Exception {
    mockMvc
        .perform(
            put(RUTA)
                .contentType("image/png")
                .content(PNG)
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());

    mockMvc
        .perform(delete(RUTA).header("Authorization", como("clinica_admin")))
        .andExpect(status().isNoContent());

    mockMvc
        .perform(get(RUTA).header("Authorization", como("clinica_admin")))
        .andExpect(status().isNotFound());
  }

  @Test
  void solo_el_clinica_admin_gestiona_el_logo() throws Exception {
    for (String rol : List.of("veterinario", "recepcionista", "cliente")) {
      mockMvc
          .perform(get(RUTA).header("Authorization", como(rol)))
          .andExpect(status().isForbidden());
    }
  }
}
