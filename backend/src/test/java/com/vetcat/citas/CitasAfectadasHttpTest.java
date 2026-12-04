package com.vetcat.citas;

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
import java.time.OffsetDateTime;
import java.time.ZoneId;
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

/** Citas afectadas al desactivar un consultorio o un veterinario (CON-005 a CON-009). */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class CitasAfectadasHttpTest {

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
  @Autowired JdbcTemplate jdbc;

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  @BeforeEach
  void preparaClinicas() {
    if (norte == null) {
      norte = aprovisionamiento.aprovisionar(alta("Norte", "norte-af@vetcat.dev"));
      sur = aprovisionamiento.aprovisionar(alta("Sur", "sur-af@vetcat.dev"));
    }
    for (ClinicaResponse clinica : List.of(norte, sur)) {
      String e = clinica.esquema();
      jdbc.update(
          "TRUNCATE "
              + e
              + ".cita, "
              + e
              + ".consultorio, "
              + e
              + ".mascota, "
              + e
              + ".propietario RESTART IDENTITY CASCADE");
      jdbc.update(
          "INSERT INTO " + e + ".propietario (nombre, telefono) VALUES ('Ana', '5511111111')");
      jdbc.update(
          "INSERT INTO "
              + e
              + ".mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'PERRO')");
      jdbc.update("INSERT INTO " + e + ".consultorio (nombre) VALUES ('Uno')");
      jdbc.update("INSERT INTO " + e + ".consultorio (nombre) VALUES ('Dos')");
    }
    String e = norte.esquema();
    OffsetDateTime futuro = OffsetDateTime.now(ZoneId.of("America/Mexico_City")).plusDays(2);
    cita(e, 1, 101, futuro, "PENDIENTE");
    cita(e, 1, 101, futuro.plusHours(1), "CONFIRMADA");
    cita(e, 1, 102, futuro.plusHours(2), "PENDIENTE");
    cita(e, 2, 101, futuro.plusHours(3), "PENDIENTE");
    cita(e, 1, 101, futuro.minusDays(10), "PENDIENTE");
    jdbc.update(
        "INSERT INTO "
            + e
            + ".cita (mascota_id, veterinario_id, consultorio_id, tipo, inicio,"
            + " fin, estado, cancelada_por, motivo_cancelacion) VALUES (1, 101, 1, 'CONSULTORIO', ?, ?,"
            + " 'CANCELADA', 101, 'Prueba')",
        futuro.plusHours(4),
        futuro.plusHours(5));
  }

  private void cita(
      String esquema, long consultorio, long veterinario, OffsetDateTime inicio, String estado) {
    jdbc.update(
        "INSERT INTO "
            + esquema
            + ".cita (mascota_id, veterinario_id, consultorio_id, tipo, inicio,"
            + " fin, estado) VALUES (1, ?, ?, 'CONSULTORIO', ?, ?, ?)",
        veterinario,
        consultorio,
        inicio,
        inicio.plusHours(1),
        estado);
  }

  private String como(String rol, ClinicaResponse clinica) {
    return "Bearer " + tokens.emitir("usuario-" + rol, clinica.id(), List.of(rol));
  }

  @Test
  void el_consultorio_lista_solo_sus_citas_futuras_activas() throws Exception {
    mockMvc
        .perform(
            get("/api/v1/consultorios/1/citas-afectadas")
                .header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].estado").value("PENDIENTE"))
        .andExpect(jsonPath("$.data[0].consultorioId").value(1));
  }

  @Test
  void el_veterinario_lista_sus_citas_futuras_activas() throws Exception {
    mockMvc
        .perform(
            get("/api/v1/veterinarios/101/citas-afectadas")
                .header("Authorization", como("clinica_admin", norte)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3));
  }

  @Test
  void otra_clinica_no_ve_las_citas_de_la_primera() throws Exception {
    mockMvc
        .perform(
            get("/api/v1/consultorios/1/citas-afectadas")
                .header("Authorization", como("clinica_admin", sur)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data").isEmpty());
  }

  @Test
  void solo_el_clinica_admin() throws Exception {
    mockMvc
        .perform(
            get("/api/v1/consultorios/1/citas-afectadas")
                .header("Authorization", como("veterinario", norte)))
        .andExpect(status().isForbidden());
    mockMvc
        .perform(get("/api/v1/consultorios/1/citas-afectadas"))
        .andExpect(status().isUnauthorized());
  }
}
