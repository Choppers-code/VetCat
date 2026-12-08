package com.vetcat.portal;

import static org.assertj.core.api.Assertions.assertThat;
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
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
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
 * Carnet de vacunación del cliente con dos clínicas reales (POR-003): solo sus mascotas, sin lote
 * ni aplicador, con la dosis vencida calculada en la zona de la clínica, plan por clínica y cada
 * lectura auditada.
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
class PortalCarnetTest {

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
  private static long planConPortal;
  private static long planSinPortal;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  /**
   * En A: Ana (propietario 1) con Luna (1) y Max (2), y Beto (2) con Rex (3); ANA está vinculada a
   * Ana y BETO a Beto. En B: ANA vinculada a su propietario 1, con Nube (1).
   */
  @BeforeEach
  void preparaLasClinicas() throws SQLException {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
      planConPortal = nuevoPlan("portal_cliente");
      planSinPortal = nuevoPlan("recordatorios");
    }
    ejecuta(
        "UPDATE catalogo.clinica SET plan_id = %d WHERE id IN (%d, %d)"
            .formatted(planConPortal, clinicaA.id(), clinicaB.id()));
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB)) {
      String e = clinica.esquema();
      ejecuta(
          ("TRUNCATE %1$s.vacuna_aplicada_version, %1$s.vacuna_aplicada, %1$s.vacuna_catalogo,"
                  + " %1$s.auditoria, %1$s.vinculacion_portal, %1$s.mascota, %1$s.propietario"
                  + " RESTART IDENTITY CASCADE")
              .formatted(e));
      ejecuta(
          "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111'),".formatted(e)
              + " ('Beto', '5522222222')");
      ejecuta(
          "INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias) VALUES".formatted(e)
              + " ('Rabia', 'PERRO', 365), ('Felina', 'GATO', 180)");
      vincula(clinica, 1, ANA);
      vincula(clinica, 2, BETO);
    }
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'GATO'),"
                .formatted(clinicaA.esquema())
            + " (1, 'Max', 'PERRO'), (2, 'Rex', 'PERRO')");
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Nube', 'GATO')"
            .formatted(clinicaB.esquema()));
  }

  @Test
  void el_carnet_trae_solo_lo_permitido_y_agrupa_por_vacuna_de_la_mas_reciente_a_la_mas_antigua()
      throws Exception {
    aplicacion(clinicaA, 1, 1, fecha("2026-01-10"), fecha("2027-01-10"), "L-1", 1);
    aplicacion(clinicaA, 1, 1, fecha("2025-01-10"), fecha("2026-01-10"), "L-0", 1);
    aplicacion(clinicaA, 1, 2, fecha("2026-02-01"), fecha("2026-07-31"), "L-2", 1);

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].vacunaId").value(2))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Felina"))
        .andExpect(jsonPath("$.data[0].fechaAplicacion").value("2026-02-01"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value("2026-07-31"))
        .andExpect(jsonPath("$.data[0].vencida").isBoolean())
        .andExpect(jsonPath("$.data[1].vacunaNombre").value("Rabia"))
        .andExpect(jsonPath("$.data[1].fechaAplicacion").value("2026-01-10"))
        .andExpect(jsonPath("$.data[2].fechaAplicacion").value("2025-01-10"))
        .andExpect(jsonPath("$.data[0].lote").doesNotExist())
        .andExpect(jsonPath("$.data[0].veterinarioId").doesNotExist())
        .andExpect(jsonPath("$.data[0].observaciones").doesNotExist())
        .andExpect(jsonPath("$.data[0].version").doesNotExist())
        .andExpect(jsonPath("$.data[0].proximaDosisCalculada").doesNotExist());

    assertThat(auditorias(clinicaA)).isEqualTo("1");
  }

  @Test
  void la_dosis_vencida_se_decide_en_la_zona_de_la_clinica_justo_en_el_borde() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    // Una vacuna por fecha: el borde se prueba sin mezclarlo con la regla del refuerzo.
    ejecuta(
        ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias)"
                + " VALUES ('Moquillo', 'PERRO', 365)")
            .formatted(clinicaA.esquema()));
    long vacuna = 1;
    for (LocalDate proxima : List.of(hoy.minusDays(1), hoy, hoy.plusDays(1))) {
      aplicacion(clinicaA, 1, vacuna++, proxima.minusDays(365), proxima, null, 1);
    }

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].proximaDosis").value(hoy.plusDays(1).toString()))
        .andExpect(jsonPath("$.data[0].vencida").value(false))
        .andExpect(jsonPath("$.data[1].proximaDosis").value(hoy.toString()))
        .andExpect(jsonPath("$.data[1].vencida").value(false))
        .andExpect(jsonPath("$.data[2].proximaDosis").value(hoy.minusDays(1).toString()))
        .andExpect(jsonPath("$.data[2].vencida").value(true));
  }

  @Test
  void solo_la_aplicacion_mas_reciente_de_cada_vacuna_puede_marcarse_vencida() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    // Rabia: la dosis anterior ya venció, pero el refuerzo está vigente.
    aplicacion(clinicaA, 1, 1, hoy.minusDays(400), hoy.minusDays(35), null, 1);
    aplicacion(clinicaA, 1, 1, hoy.minusDays(30), hoy.plusDays(335), null, 1);
    // Felina: la más reciente también venció; la anterior sigue sin marcarse.
    aplicacion(clinicaA, 1, 2, hoy.minusDays(500), hoy.minusDays(320), null, 1);
    aplicacion(clinicaA, 1, 2, hoy.minusDays(200), hoy.minusDays(20), null, 1);

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(4))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Rabia"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value(hoy.plusDays(335).toString()))
        .andExpect(jsonPath("$.data[0].vencida").value(false))
        .andExpect(jsonPath("$.data[1].vacunaNombre").value("Rabia"))
        .andExpect(jsonPath("$.data[1].proximaDosis").value(hoy.minusDays(35).toString()))
        .andExpect(jsonPath("$.data[1].vencida").value(false))
        .andExpect(jsonPath("$.data[2].vacunaNombre").value("Felina"))
        .andExpect(jsonPath("$.data[2].proximaDosis").value(hoy.minusDays(20).toString()))
        .andExpect(jsonPath("$.data[2].vencida").value(true))
        .andExpect(jsonPath("$.data[3].vacunaNombre").value("Felina"))
        .andExpect(jsonPath("$.data[3].proximaDosis").value(hoy.minusDays(320).toString()))
        .andExpect(jsonPath("$.data[3].vencida").value(false));
  }

  @Test
  void una_aplicacion_corregida_se_cuenta_una_vez_y_con_su_fecha_vigente() throws Exception {
    long id = aplicacion(clinicaA, 1, 1, fecha("2026-03-01"), fecha("2027-03-01"), null, 2);
    version(clinicaA, id, 1, fecha("2026-01-10"), fecha("2027-01-10"));
    version(clinicaA, id, 2, fecha("2026-03-01"), fecha("2027-03-01"));

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].fechaAplicacion").value("2026-03-01"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value("2027-03-01"));
  }

  @Test
  void cada_clinica_ve_solo_su_carnet_y_lo_ajeno_o_inexistente_no_existe_ni_se_audita()
      throws Exception {
    aplicacion(clinicaA, 1, 1, fecha("2026-01-10"), fecha("2027-01-10"), null, 1);
    aplicacion(clinicaB, 1, 2, fecha("2026-03-01"), fecha("2026-08-28"), null, 1);

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Rabia"));
    como(ANA, "cliente", clinicaB, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Felina"));

    como(ANA, "cliente", clinicaA, ruta(3)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaB, ruta(3)).andExpect(status().isNotFound());
    como(ANA, "cliente", clinicaA, ruta(99)).andExpect(status().isNotFound());
    como(UUID.randomUUID(), "cliente", clinicaA, ruta(1)).andExpect(status().isNotFound());

    assertThat(auditorias(clinicaA)).isEqualTo("1");
    assertThat(auditorias(clinicaB)).isEqualTo("1");
  }

  @Test
  void una_mascota_dada_de_baja_conserva_su_carnet_si_el_propietario_sigue_activo()
      throws Exception {
    aplicacion(clinicaA, 1, 1, fecha("2026-01-10"), fecha("2027-01-10"), null, 1);
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));

    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));

    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));
    como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isNotFound());
  }

  @Test
  void sin_la_funcion_portal_cliente_responde_422_y_quitarla_de_una_clinica_no_afecta_a_la_otra()
      throws Exception {
    aplicacion(clinicaA, 1, 1, fecha("2026-01-10"), fecha("2027-01-10"), null, 1);

    ejecuta(
        "UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d"
            .formatted(planSinPortal, clinicaB.id()));
    como(ANA, "cliente", clinicaB, ruta(1)).andExpect(status().is(422));
    como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isOk());
  }

  @Test
  void cada_lectura_queda_auditada_con_la_cuenta_y_la_mascota() throws Exception {
    como(ANA, "cliente", clinicaA, ruta(1))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
    como(ANA, "cliente", clinicaA, ruta(1)).andExpect(status().isOk());

    assertThat(auditorias(clinicaA)).isEqualTo("2");
    assertThat(
            valor(
                "SELECT DISTINCT actor_keycloak_id || ':' || entidad || ':' || entidad_id"
                    + " FROM %s.auditoria WHERE accion = 'CARNET_LEIDO_CLIENTE'"
                        .formatted(clinicaA.esquema())))
        .isEqualTo(ANA + ":mascota:1");
  }

  @ParameterizedTest(name = "{0} no entra al carnet del cliente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, ruta(1)).andExpect(status().isForbidden());
    mockMvc.perform(get(ruta(1))).andExpect(status().isUnauthorized());
  }

  // ---------- Ayudas ----------

  private static String ruta(long mascota) {
    return "/api/v1/portal/mascotas/" + mascota + "/vacunas";
  }

  private ResultActions como(UUID cuenta, String rol, ClinicaResponse clinica, String ruta)
      throws Exception {
    String token = tokens.emitir(cuenta.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(get(ruta).header("Authorization", "Bearer " + token));
  }

  private static LocalDate fecha(String fecha) {
    return LocalDate.parse(fecha);
  }

  /** Aplicación vigente; el intervalo guardado sale de las dos fechas para cumplir el esquema. */
  private static long aplicacion(
      ClinicaResponse clinica,
      long mascota,
      long vacuna,
      LocalDate fecha,
      LocalDate proxima,
      String lote,
      int version)
      throws SQLException {
    int intervalo = (int) ChronoUnit.DAYS.between(fecha, proxima);
    return Long.parseLong(
        valor(
            ("INSERT INTO %s.vacuna_aplicada (mascota_id, vacuna_id, fecha_aplicacion,"
                    + " proxima_dosis_calculada, proxima_dosis, proxima_dosis_ajustada, lote,"
                    + " observaciones, veterinario_id, intervalo_dias, version)"
                    + " VALUES (%d, %d, '%s', '%s', '%s', false, %s, 'nota interna', 1, %d, %d)"
                    + " RETURNING id")
                .formatted(
                    clinica.esquema(),
                    mascota,
                    vacuna,
                    fecha,
                    proxima,
                    proxima,
                    lote == null ? "NULL" : "'" + lote + "'",
                    intervalo,
                    version)));
  }

  private static void version(
      ClinicaResponse clinica, long aplicacion, int numero, LocalDate fecha, LocalDate proxima)
      throws SQLException {
    int intervalo = (int) ChronoUnit.DAYS.between(fecha, proxima);
    ejecuta(
        ("INSERT INTO %s.vacuna_aplicada_version (vacuna_aplicada_id, numero, fecha_aplicacion,"
                + " proxima_dosis_calculada, proxima_dosis, proxima_dosis_ajustada, intervalo_dias,"
                + " veterinario_id, autor_keycloak_id) VALUES (%d, %d, '%s', '%s', '%s', false,"
                + " %d, 1, '%s')")
            .formatted(
                clinica.esquema(),
                aplicacion,
                numero,
                fecha,
                proxima,
                proxima,
                intervalo,
                UUID.randomUUID()));
  }

  private static String auditorias(ClinicaResponse clinica) throws SQLException {
    return valor(
        "SELECT count(*) FROM %s.auditoria WHERE accion = 'CARNET_LEIDO_CLIENTE'"
            .formatted(clinica.esquema()));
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
