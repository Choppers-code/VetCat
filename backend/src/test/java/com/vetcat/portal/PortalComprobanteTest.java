package com.vetcat.portal;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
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
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.openpdf.text.pdf.PdfReader;
import org.openpdf.text.pdf.parser.PdfTextExtractor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Comprobante de cita en PDF (AGE-015): solo el de una cita propia, sin datos clínicos y marcado si
 * está cancelada.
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
class PortalComprobanteTest {

  private static final String RUTA = "/api/v1/portal/citas";
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID ANA = UUID.randomUUID();
  private static final UUID BETO = UUID.randomUUID();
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

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;
  private static ClinicaResponse sinPortal;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  /**
   * En A: Ana (propietario 1) con Luna (1) y Max (2), y Beto (2) con Rex (3). Cuentas vinculadas:
   * ANA a Ana y BETO a Beto. En B: la cuenta ANA vinculada a su propietario 1, con Nube (1).
   */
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
    }
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB, sinPortal)) {
      String e = clinica.esquema();
      ejecuta(
          "TRUNCATE %1$s.cita, %1$s.consultorio, %1$s.mascota, %1$s.propietario".formatted(e)
              + " RESTART IDENTITY CASCADE");
      ejecuta(
          "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111'),".formatted(e)
              + " ('Beto', '5522222222')");
      ejecuta("INSERT INTO %s.consultorio (nombre) VALUES ('Consultorio 1')".formatted(e));
      ejecuta(
          "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol)"
              + " VALUES ('%s', %d, 'veterinario') ON CONFLICT DO NOTHING"
                  .formatted(VET, clinica.id()));
    }
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'GATO'),"
                .formatted(clinicaA.esquema())
            + " (1, 'Max', 'PERRO'), (2, 'Rex', 'PERRO')");
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Nube', 'GATO')"
            .formatted(clinicaB.esquema()));
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Sol', 'GATO')"
            .formatted(sinPortal.esquema()));
    vincula(clinicaA, 1, ANA);
    vincula(clinicaA, 2, BETO);
    vincula(clinicaB, 1, ANA);
    vincula(sinPortal, 1, ANA);
  }

  @Test
  void el_cliente_descarga_el_comprobante_de_su_cita_sin_datos_clinicos() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 48);
    ejecuta("UPDATE %s.cita SET motivo = 'Vomito' WHERE id = 1".formatted(clinicaA.esquema()));
    ejecuta(
        "UPDATE catalogo.usuario_clinica SET nombre = 'Dra. Vega' WHERE keycloak_id = '%s'"
            .formatted(VET));

    String texto =
        texto(
            como(ANA, "cliente", clinicaA, ruta(1))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Type", "application/pdf"))
                .andExpect(header().string("Cache-Control", "no-store")));

    for (String esperado :
        List.of("Clínica A", "Luna", "Dra. Vega", "Consultorio 1", "Hora:", "Confirmada")) {
      assertTrue(texto.contains(esperado), "falta «" + esperado + "» en: " + texto);
    }
    assertFalse(texto.contains("Vomito"), "el motivo es un dato clínico");
    assertFalse(texto.contains("CANCELADA"), "no está cancelada");
  }

  @Test
  void una_cita_cancelada_sale_marcada() throws Exception {
    cita(clinicaA, 1, "CANCELADA", 48);

    String texto = texto(como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isOk()));

    assertTrue(texto.contains("CANCELADA"), "falta la marca en: " + texto);
  }

  @Test
  void una_cita_ajena_inexistente_o_de_otra_clinica_responde_404() throws Exception {
    cita(clinicaA, 3, "CONFIRMADA", 24); // de Rex, mascota de Beto
    cita(clinicaB, 1, "CONFIRMADA", 24);
    cita(clinicaB, 1, "CONFIRMADA", 48);

    como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaA, ruta(99)).andExpect(status().isNotFound());
    // La 2 solo existe en B; con el token de A no se ve.
    como(ANA, "cliente", clinicaA, ruta(2)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaB, ruta(2)).andExpect(status().isOk());
  }

  @Test
  void con_el_propietario_dado_de_baja_ya_no_la_descarga() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 24);
    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));

    como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isNotFound());
  }

  @Test
  void sin_la_funcion_portal_cliente_responde_422() throws Exception {
    cita(sinPortal, 1, "CONFIRMADA", 24);

    como(ANA, "cliente", sinPortal, ruta(1)).andExpect(status().is(422));
  }

  @ParameterizedTest(name = "{0} no descarga el comprobante del cliente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, ruta(1)).andExpect(status().isForbidden());
    mockMvc.perform(get(ruta(1))).andExpect(status().isUnauthorized());
  }

  private static String ruta(long cita) {
    return RUTA + "/" + cita + "/comprobante.pdf";
  }

  private static String texto(ResultActions respuesta) throws Exception {
    PdfReader lector = new PdfReader(respuesta.andReturn().getResponse().getContentAsByteArray());
    try {
      return new PdfTextExtractor(lector).getTextFromPage(1);
    } finally {
      lector.close();
    }
  }

  // ---------- Ayudas ----------

  private ResultActions como(UUID cuenta, String rol, ClinicaResponse clinica, String ruta)
      throws Exception {
    String token = tokens.emitir(cuenta.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(get(ruta).header("Authorization", "Bearer " + token));
  }

  private static void vincula(ClinicaResponse clinica, long propietario, UUID cuenta)
      throws SQLException {
    ejecuta(
        "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (%d, '%s')"
            .formatted(clinica.esquema(), propietario, cuenta));
  }

  /** Cita de la mascota que empieza dentro de {@code horas} (negativas, en el pasado). */
  private static void cita(ClinicaResponse clinica, long mascota, String estado, int horas)
      throws SQLException {
    long veterinarioId =
        Long.parseLong(
            valor(
                "SELECT id FROM catalogo.usuario_clinica WHERE keycloak_id = '%s' AND clinica_id = %d AND rol = 'veterinario'"
                    .formatted(VET, clinica.id())));
    ZonedDateTime inicio = ZonedDateTime.now(ZONA).plusHours(horas);
    String columnas = "mascota_id, veterinario_id, consultorio_id, tipo, inicio, fin, estado";
    String valores =
        "%d, %d, 1, 'CONSULTORIO', '%s', '%s', '%s'"
            .formatted(
                mascota,
                veterinarioId,
                inicio.toOffsetDateTime(),
                inicio.plusMinutes(30).toOffsetDateTime(),
                estado);
    if ("CANCELADA".equals(estado)) {
      columnas += ", cancelada_por, motivo_cancelacion";
      valores += ", " + veterinarioId + ", 'Cancelada'";
    }
    ejecuta("INSERT INTO %s.cita (%s) VALUES (%s)".formatted(clinica.esquema(), columnas, valores));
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
