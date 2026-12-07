package com.vetcat.portal;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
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

/**
 * Resumen de consultas y receta del cliente con dos clínicas reales (POR-004 y EXP-009): solo lo
 * suyo, solo lo permitido y cada lectura auditada.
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
class PortalConsultasTest {

  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID ANA = UUID.randomUUID();
  private static final UUID BETO = UUID.randomUUID();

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
          "TRUNCATE %1$s.consulta, %1$s.auditoria, %1$s.mascota, %1$s.propietario".formatted(e)
              + " RESTART IDENTITY CASCADE");
      ejecuta(
          "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111'),".formatted(e)
              + " ('Beto', '5522222222')");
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
  void el_cliente_ve_solo_los_cinco_datos_de_la_ultima_version_de_las_cerradas() throws Exception {
    long cerrada = consulta(clinicaA, 1, true);
    version(clinicaA, cerrada, 1, "Motivo viejo", "Diagnostico viejo", "Amoxicilina");
    version(clinicaA, cerrada, 2, "Vómito", "Gastritis", "Omeprazol");
    version(clinicaA, consulta(clinicaA, 1, false), 1, "Abierta", "Pendiente", "Nada");

    String cuerpo =
        como(ANA, "cliente", clinicaA, historial(1))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.length()").value(1))
            .andExpect(jsonPath("$.data[0].id").value(cerrada))
            .andExpect(jsonPath("$.data[0].fecha").value(org.hamcrest.Matchers.endsWith("-06:00")))
            .andExpect(jsonPath("$.data[0].motivo").value("Vómito"))
            .andExpect(jsonPath("$.data[0].diagnosticos[0]").value("Gastritis"))
            .andExpect(jsonPath("$.data[0].tratamientos[0]").value("Dieta blanda"))
            .andExpect(jsonPath("$.data[0].medicamentos[0].nombre").value("Omeprazol"))
            .andReturn()
            .getResponse()
            .getContentAsString(java.nio.charset.StandardCharsets.UTF_8);

    org.assertj.core.api.Assertions.assertThat(cuerpo)
        .doesNotContain("anamnesis", "exploracion", "notas", "Secreto", "viejo", "autor", "numero");
    org.assertj.core.api.Assertions.assertThat(lecturas(clinicaA, "HISTORIAL_LEIDO_CLIENTE"))
        .isEqualTo("1");
  }

  @Test
  void descarga_la_receta_de_su_mascota_y_queda_auditada() throws Exception {
    long id = consulta(clinicaA, 1, true);
    version(clinicaA, id, 1, "Vómito", "Gastritis", "Omeprazol");

    como(ANA, "cliente", clinicaA, receta(id))
        .andExpect(status().isOk())
        .andExpect(content().contentType(MediaType.APPLICATION_PDF));

    org.assertj.core.api.Assertions.assertThat(lecturas(clinicaA, "RECETA_DESCARGADA"))
        .isEqualTo("1");
  }

  @Test
  void lo_de_otra_cuenta_otra_clinica_o_sin_cerrar_no_existe_y_no_se_audita() throws Exception {
    long deBeto = consulta(clinicaA, 3, true);
    version(clinicaA, deBeto, 1, "Cojera", "Esguince", "Meloxicam");
    long abierta = consulta(clinicaA, 1, false);
    version(clinicaA, abierta, 1, "Vómito", "Gastritis", "Omeprazol");

    como(ANA, "cliente", clinicaA, historial(3)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaA, receta(deBeto)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaA, receta(abierta)).andExpect(status().isNotFound());
    // En B no existe la consulta de la clínica A.
    como(ANA, "cliente", clinicaB, receta(deBeto)).andExpect(status().isNotFound());
    como(UUID.randomUUID(), "cliente", clinicaA, historial(1)).andExpect(status().isNotFound());
    org.assertj.core.api.Assertions.assertThat(
            valor("SELECT count(*) FROM %s.auditoria".formatted(clinicaA.esquema())))
        .isEqualTo("0");
  }

  @Test
  void la_mascota_de_baja_conserva_su_historial_pero_no_con_el_propietario_de_baja()
      throws Exception {
    version(clinicaA, consulta(clinicaA, 1, true), 1, "Vómito", "Gastritis", "Omeprazol");
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));
    como(ANA, "cliente", clinicaA, historial(1)).andExpect(jsonPath("$.data.length()").value(1));

    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));
    como(ANA, "cliente", clinicaA, historial(1)).andExpect(status().isNotFound());
  }

  @Test
  void sin_la_funcion_portal_cliente_responde_422() throws Exception {
    como(ANA, "cliente", sinPortal, historial(1)).andExpect(status().is(422));
    como(ANA, "cliente", sinPortal, receta(1)).andExpect(status().is(422));
  }

  @ParameterizedTest(name = "{0} no entra a las consultas del cliente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, historial(1)).andExpect(status().isForbidden());
    como(UUID.randomUUID(), rol, clinicaA, receta(1)).andExpect(status().isForbidden());
    mockMvc.perform(get(historial(1))).andExpect(status().isUnauthorized());
    mockMvc.perform(get(receta(1))).andExpect(status().isUnauthorized());
  }

  // ---------- Ayudas ----------

  private static String historial(long mascota) {
    return "/api/v1/portal/mascotas/" + mascota + "/consultas";
  }

  private static String receta(long consulta) {
    return "/api/v1/portal/consultas/" + consulta + "/receta.pdf";
  }

  private static long consulta(ClinicaResponse clinica, long mascota, boolean cerrada)
      throws SQLException {
    return Long.parseLong(
        valor(
            "INSERT INTO %s.consulta (mascota_id, veterinario_keycloak_id, estado, cerrada_en)"
                    .formatted(clinica.esquema())
                + " VALUES (%d, '%s', '%s', %s) RETURNING id"
                    .formatted(
                        mascota,
                        UUID.randomUUID(),
                        cerrada ? "CERRADA" : "ABIERTA",
                        cerrada ? "now()" : "NULL")));
  }

  private static void version(
      ClinicaResponse clinica,
      long consulta,
      int numero,
      String motivo,
      String diagnostico,
      String medicamento)
      throws SQLException {
    String e = clinica.esquema();
    String id =
        valor(
            "INSERT INTO %s.consulta_version (consulta_id, numero, autor_keycloak_id, motivo,"
                    .formatted(e)
                + " anamnesis, exploracion) VALUES (%d, %d, '%s', '%s', 'Secreto', 'Secreto')"
                    .formatted(consulta, numero, UUID.randomUUID(), motivo)
                + " RETURNING id");
    ejecuta(
        "INSERT INTO %s.diagnostico (version_id, texto) VALUES (%s, '%s')"
            .formatted(e, id, diagnostico));
    ejecuta(
        "INSERT INTO %s.tratamiento (version_id, texto) VALUES (%s, 'Dieta blanda')"
            .formatted(e, id));
    ejecuta("INSERT INTO %s.nota (version_id, texto) VALUES (%s, 'Secreto')".formatted(e, id));
    ejecuta(
        "INSERT INTO %s.receta_medicamento (version_id, orden, nombre, dosis, frecuencia,"
                .formatted(e)
            + " duracion) VALUES (%s, 1, '%s', '5 mg', 'cada 24 h', '5 días')"
                .formatted(id, medicamento));
  }

  private static String lecturas(ClinicaResponse clinica, String accion) throws SQLException {
    return valor(
        "SELECT count(*) FROM %s.auditoria WHERE accion = '%s'"
            .formatted(clinica.esquema(), accion));
  }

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
