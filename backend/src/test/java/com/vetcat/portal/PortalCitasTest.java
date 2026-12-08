package com.vetcat.portal;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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
import java.time.ZonedDateTime;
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
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Citas del cliente con dos clínicas reales (AGE-014 y POR-002): solo las de sus mascotas, con su
 * estado, sin datos internos y solo donde el plan incluye {@code portal_cliente}.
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
class PortalCitasTest {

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
  void el_cliente_ve_las_citas_de_sus_mascotas_con_su_estado_y_sin_datos_internos()
      throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 48);
    cita(clinicaA, 2, "PENDIENTE", 72);
    cita(clinicaA, 1, "ATENDIDA", -48);
    cita(clinicaA, 3, "CONFIRMADA", 24); // de Rex, mascota de Beto

    como(ANA, "cliente", clinicaA, RUTA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Max"))
        .andExpect(jsonPath("$.data[0].estado").value("PENDIENTE"))
        .andExpect(jsonPath("$.data[1].estado").value("CONFIRMADA"))
        .andExpect(jsonPath("$.data[2].estado").value("ATENDIDA"))
        .andExpect(jsonPath("$.data[0].tipo").value("CONSULTORIO"))
        .andExpect(jsonPath("$.data[0].veterinarioId").doesNotExist())
        .andExpect(jsonPath("$.data[0].consultorioId").doesNotExist())
        .andExpect(jsonPath("$.data[0].direccion").doesNotExist())
        // Hora de pared de la clínica con su desplazamiento, no UTC (la app no la convierte).
        .andExpect(jsonPath("$.data[0].inicio").value(org.hamcrest.Matchers.endsWith("-06:00")))
        .andExpect(jsonPath("$.data[0].fin").value(org.hamcrest.Matchers.endsWith("-06:00")));
    como(BETO, "cliente", clinicaA, RUTA)
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Rex"));
  }

  @Test
  void las_proximas_son_solo_las_vivas_futuras_de_la_mas_cercana_a_la_mas_lejana()
      throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 72);
    cita(clinicaA, 2, "PENDIENTE", 24);
    cita(clinicaA, 1, "CANCELADA", 48);
    cita(clinicaA, 1, "ATENDIDA", -48);
    cita(clinicaA, 2, "NO_ASISTIO", -24);

    como(ANA, "cliente", clinicaA, RUTA + "?proximas=true")
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].estado").value("PENDIENTE"))
        .andExpect(jsonPath("$.data[1].estado").value("CONFIRMADA"));
  }

  @Test
  void una_cuenta_en_dos_clinicas_ve_solo_las_de_la_clinica_de_su_token() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 24);
    cita(clinicaB, 1, "PENDIENTE", 24);
    cita(clinicaB, 1, "CONFIRMADA", 48);

    como(ANA, "cliente", clinicaA, RUTA).andExpect(jsonPath("$.data.length()").value(1));
    como(ANA, "cliente", clinicaB, RUTA)
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Nube"));
  }

  @Test
  void sin_vinculacion_o_con_el_propietario_dado_de_baja_no_ve_citas() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 24);

    como(UUID.randomUUID(), "cliente", clinicaA, RUTA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));
    como(ANA, "cliente", clinicaA, RUTA).andExpect(jsonPath("$.data.length()").value(0));
    ejecuta("UPDATE %s.propietario SET activo = true WHERE id = 1".formatted(clinicaA.esquema()));
    como(ANA, "cliente", clinicaA, RUTA).andExpect(jsonPath("$.data.length()").value(1));
  }

  @Test
  void una_mascota_dada_de_baja_no_aporta_citas() throws Exception {
    cita(clinicaA, 2, "CONFIRMADA", 24);
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 2".formatted(clinicaA.esquema()));

    como(ANA, "cliente", clinicaA, RUTA).andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void la_cita_dice_si_hay_una_cancelacion_pedida_y_por_que_se_rechazo() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 72);
    cita(clinicaA, 1, "CONFIRMADA", 48);
    cita(clinicaA, 1, "CONFIRMADA", 24);
    solicitud(clinicaA, 1, "PENDIENTE");
    solicitud(clinicaA, 2, "RECHAZADA");

    como(ANA, "cliente", clinicaA, RUTA)
        .andExpect(jsonPath("$.data[0].cancelacionSolicitada").value(true))
        .andExpect(jsonPath("$.data[0].motivoRechazoCancelacion").doesNotExist())
        .andExpect(jsonPath("$.data[1].cancelacionSolicitada").value(false))
        .andExpect(jsonPath("$.data[1].motivoRechazoCancelacion").value("Sin espacio"))
        .andExpect(jsonPath("$.data[2].cancelacionSolicitada").value(false))
        .andExpect(jsonPath("$.data[2].motivoRechazoCancelacion").doesNotExist());
  }

  @Test
  void manda_la_ultima_solicitud_y_una_cita_que_ya_no_esta_viva_no_las_muestra() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 48);
    cita(clinicaA, 1, "ATENDIDA", -48);
    solicitud(clinicaA, 1, "RECHAZADA");
    solicitud(clinicaA, 1, "PENDIENTE");
    solicitud(clinicaA, 2, "RECHAZADA");

    como(ANA, "cliente", clinicaA, RUTA)
        .andExpect(jsonPath("$.data[0].cancelacionSolicitada").value(true))
        .andExpect(jsonPath("$.data[0].motivoRechazoCancelacion").doesNotExist())
        .andExpect(jsonPath("$.data[1].cancelacionSolicitada").value(false))
        .andExpect(jsonPath("$.data[1].motivoRechazoCancelacion").doesNotExist());
  }

  @Test
  void sin_la_funcion_portal_cliente_responde_422_y_la_otra_clinica_sigue() throws Exception {
    cita(sinPortal, 1, "CONFIRMADA", 24);
    cita(clinicaA, 1, "CONFIRMADA", 24);

    como(ANA, "cliente", sinPortal, RUTA).andExpect(status().is(422));
    como(ANA, "cliente", clinicaA, RUTA).andExpect(status().isOk());
  }

  @ParameterizedTest(name = "{0} no entra a las citas del cliente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, RUTA).andExpect(status().isForbidden());
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
  }

  // ---------- Ayudas ----------

  // ---------- Una cita por id (#549) ----------

  @Test
  void el_cliente_abre_una_cita_propia_sin_datos_internos() throws Exception {
    cita(clinicaA, 1, "CONFIRMADA", 48);

    como(ANA, "cliente", clinicaA, RUTA + "/1")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data.veterinarioId").doesNotExist())
        .andExpect(jsonPath("$.data.consultorioId").doesNotExist());
  }

  @Test
  void una_cita_ajena_o_de_otra_clinica_responde_404_al_cliente() throws Exception {
    cita(clinicaA, 3, "CONFIRMADA", 24); // de Rex, mascota de Beto
    cita(clinicaB, 1, "CONFIRMADA", 24);
    cita(clinicaB, 1, "CONFIRMADA", 48);

    como(ANA, "cliente", clinicaA, RUTA + "/1").andExpect(status().isNotFound());
    // La 2 solo existe en B; con el token de A no se ve.
    como(ANA, "cliente", clinicaA, RUTA + "/2").andExpect(status().isNotFound());
    como(ANA, "cliente", sinPortal, RUTA + "/1").andExpect(status().is(422));
  }

  @Test
  void el_personal_abre_una_cita_de_su_clinica_y_no_la_de_otra() throws Exception {
    cita(clinicaA, 1, "CANCELADA", -48);
    cita(clinicaB, 1, "CONFIRMADA", 24);
    cita(clinicaB, 1, "CONFIRMADA", 48);

    for (String rol : List.of("clinica_admin", "recepcionista", "veterinario")) {
      como(VET, rol, clinicaA, "/api/v1/citas/1")
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.mascotaNombre").value("Luna"))
          .andExpect(jsonPath("$.data.estado").value("CANCELADA"));
      como(VET, rol, clinicaA, "/api/v1/citas/2").andExpect(status().isNotFound());
    }
    como(ANA, "cliente", clinicaA, "/api/v1/citas/1").andExpect(status().isForbidden());
    como(VET, "super_admin", clinicaA, "/api/v1/citas/1").andExpect(status().isForbidden());
    mockMvc.perform(get("/api/v1/citas/1")).andExpect(status().isUnauthorized());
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

  /** Solicitud de cancelación de la cita; la rechazada lleva el motivo «Sin espacio». */
  private static void solicitud(ClinicaResponse clinica, long cita, String estado)
      throws SQLException {
    boolean resuelta = !"PENDIENTE".equals(estado);
    ejecuta(
        ("INSERT INTO %s.solicitud_cancelacion_cita (cita_id, cliente_keycloak_id, motivo, estado,"
                + " resuelta_por, motivo_resolucion, resuelta_en)"
                + " VALUES (%d, '%s', 'Viaje', '%s', %s)")
            .formatted(
                clinica.esquema(),
                cita,
                ANA,
                estado,
                resuelta ? "1, 'Sin espacio', now()" : "NULL, NULL, NULL"));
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
