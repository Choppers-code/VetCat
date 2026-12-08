package com.vetcat.portal;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Veterinarios y horarios libres del portal (AGE-017). */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class PortalAgendaTest {

  private static final String VETERINARIOS = "/api/v1/portal/veterinarios";
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID ANA = UUID.randomUUID();
  private static final UUID VET = UUID.randomUUID();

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
    ejecuta("CREATE SCHEMA catalogo");
    Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();
  }

  private static final LocalDate FECHA = LocalDate.now(ZONA).plusDays(3);

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;
  private static ClinicaResponse sinPortal;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  /** Cada clínica: un veterinario y dos consultorios abiertos de 09:00 a 10:00. */
  @BeforeEach
  void preparaLasClinicas() throws SQLException {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
      sinPortal = aprovisionamiento.aprovisionar(alta("Clínica C", "c@vetcat.dev"));
      long conPortal = nuevoPlan("portal_cliente");
      ejecuta(
          "UPDATE catalogo.clinica SET plan_id = %d WHERE id IN (%d, %d)"
              .formatted(conPortal, clinicaA.id(), clinicaB.id()));
      ejecuta(
          "UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d"
              .formatted(nuevoPlan("recordatorios"), sinPortal.id()));
      for (ClinicaResponse clinica : List.of(clinicaA, clinicaB, sinPortal)) {
        ejecuta(
            ("INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol, nombre)"
                    + " VALUES ('%s', %d, 'veterinario', 'Vet %d')")
                .formatted(UUID.randomUUID(), clinica.id(), clinica.id()));
      }
    }
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB, sinPortal)) {
      String e = clinica.esquema();
      ejecuta(
          "TRUNCATE %1$s.cita, %1$s.consultorio, %1$s.mascota, %1$s.propietario".formatted(e)
              + " RESTART IDENTITY CASCADE");
      ejecuta("INSERT INTO %s.consultorio (nombre) VALUES ('Uno'), ('Dos')".formatted(e));
      ejecuta(
          ("INSERT INTO %s.horario_consultorio (consultorio_id, dia_semana, inicio, fin)"
                  + " VALUES (1, %2$d, '09:00', '10:00'), (2, %2$d, '09:00', '10:00')")
              .formatted(e, FECHA.getDayOfWeek().getValue()));
      horarioDelVeterinarioSiExiste(clinica);
    }
    String a = clinicaA.esquema();
    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111')".formatted(a));
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'GATO')"
            .formatted(a));
    ejecuta(
        "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (1, '%s')"
            .formatted(a, ANA));
  }

  @Test
  void lista_solo_los_veterinarios_de_la_clinica_con_id_y_nombre() throws Exception {
    como("cliente", clinicaA, VETERINARIOS)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(veterinario(clinicaA)))
        .andExpect(jsonPath("$.data[0].nombre").value("Vet " + clinicaA.id()))
        .andExpect(jsonPath("$.data[0].keycloakId").doesNotExist());
  }

  @Test
  void cada_franja_trae_un_consultorio_libre_y_sirve_para_pedir_la_cita() throws Exception {
    como("cliente", clinicaA, franjas(veterinario(clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].consultorioId").value(1));

    String solicitud =
        ("{\"mascotaId\":1,\"veterinarioId\":%d,\"consultorioId\":1,\"inicio\":\"%s\","
                + "\"duracionMinutos\":30}")
            .formatted(veterinario(clinicaA), FECHA.atTime(9, 0).atZone(ZONA).toOffsetDateTime());
    mockMvc
        .perform(
            post("/api/v1/citas/solicitudes")
                .header("Authorization", token("cliente", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(solicitud))
        .andExpect(status().isCreated());

    // El veterinario ya está ocupado a las 09:00 en cualquier consultorio.
    como("cliente", clinicaA, franjas(veterinario(clinicaA)))
        .andExpect(jsonPath("$.data.length()").value(1));
  }

  @Test
  void un_veterinario_de_otra_clinica_responde_404() throws Exception {
    como("cliente", clinicaA, franjas(veterinario(clinicaB))).andExpect(status().isNotFound());
  }

  @Test
  void sin_la_funcion_portal_cliente_responde_422() throws Exception {
    como("cliente", sinPortal, VETERINARIOS).andExpect(status().is(422));
    como("cliente", sinPortal, franjas(veterinario(sinPortal))).andExpect(status().is(422));
  }

  @ParameterizedTest(name = "{0} no usa la agenda del portal")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra(String rol) throws Exception {
    como(rol, clinicaA, VETERINARIOS).andExpect(status().isForbidden());
    como(rol, clinicaA, franjas(veterinario(clinicaA))).andExpect(status().isForbidden());
    mockMvc.perform(get(VETERINARIOS)).andExpect(status().isUnauthorized());
  }

  // ---------- Ayudas ----------

  private static String franjas(long veterinario) {
    return "/api/v1/portal/disponibilidad?fecha=%s&veterinarioId=%d".formatted(FECHA, veterinario);
  }

  private String token(String rol, ClinicaResponse clinica) {
    return "Bearer " + tokens.emitir(ANA.toString(), clinica.id(), List.of(rol));
  }

  private ResultActions como(String rol, ClinicaResponse clinica, String ruta) throws Exception {
    return mockMvc.perform(get(ruta).header("Authorization", token(rol, clinica)));
  }

  private static long veterinario(ClinicaResponse clinica) throws SQLException {
    return Long.parseLong(
        valor(
            "SELECT id FROM catalogo.usuario_clinica WHERE clinica_id = %d AND rol = 'veterinario'"
                .formatted(clinica.id())));
  }

  /** El horario por veterinario (#513) puede entrar antes o después que esta prueba. */
  private static void horarioDelVeterinarioSiExiste(ClinicaResponse clinica) throws SQLException {
    String tabla = clinica.esquema() + ".horario_veterinario";
    if (!"t".equals(valor("SELECT to_regclass('%s') IS NOT NULL".formatted(tabla)))) {
      return;
    }
    ejecuta("TRUNCATE " + tabla);
    ejecuta(
        "INSERT INTO %s (veterinario_id, dia_semana, inicio, fin) VALUES (%d, %d, '09:00', '10:00')"
            .formatted(tabla, veterinario(clinica), FECHA.getDayOfWeek().getValue()));
  }

  private static long nuevoPlan(String funcion) throws SQLException {
    long plan =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Plan " + funcion + "') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (%d, '%s')"
            .formatted(plan, funcion));
    return plan;
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, ZONA.getId(), "Ana", correo);
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String valor(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }
}
