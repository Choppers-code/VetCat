package com.vetcat.citas;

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
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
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
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class CitasEstadosTest {

  private static final UUID VETERINARIO = UUID.fromString("c2d10b20-c7c6-4f82-bf11-2df6dfb94b91");
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");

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
    ejecuta("CREATE SCHEMA catalogo");
    org.flywaydb.core.Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();
  }

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  @BeforeEach
  void preparaClinicas() throws SQLException {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Agenda A", "agenda-a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Agenda B", "agenda-b@vetcat.dev"));
    }
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB)) {
      String esquema = clinica.esquema();
      ejecuta(
          "TRUNCATE "
              + esquema
              + ".consulta, "
              + esquema
              + ".cita, "
              + esquema
              + ".horario_consultorio, "
              + esquema
              + ".horario_veterinario, "
              + esquema
              + ".bloqueo_agenda, "
              + esquema
              + ".auditoria, "
              + esquema
              + ".consultorio, "
              + esquema
              + ".mascota, "
              + esquema
              + ".propietario RESTART IDENTITY CASCADE");
      ejecuta(
          "INSERT INTO "
              + esquema
              + ".propietario (nombre, telefono) VALUES ('Ana', '5511111111')");
      ejecuta(
          "INSERT INTO "
              + esquema
              + ".mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'GATO')");
      ejecuta("INSERT INTO " + esquema + ".consultorio (nombre) VALUES ('Consultorio 1')");
      ZonedDateTime inicio = inicioFuturo();
      ejecuta(
          "INSERT INTO "
              + esquema
              + ".horario_consultorio (consultorio_id, dia_semana, inicio, fin) VALUES (1, "
              + inicio.getDayOfWeek().getValue()
              + ", '00:00', '23:59')");
      ejecuta(
          "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
              + VETERINARIO
              + "', "
              + clinica.id()
              + ", 'veterinario') ON CONFLICT (keycloak_id, clinica_id, rol) DO NOTHING");
      ejecuta(
          "INSERT INTO "
              + esquema
              + ".horario_veterinario (veterinario_id, dia_semana, inicio, fin) "
              + "SELECT "
              + veterinarioId(clinica)
              + ", d, '00:00', '23:59' FROM generate_series(1, 7) d");
    }
  }

  @Test
  void confirma_una_cita_pendiente() throws Exception {
    long id = cita(clinicaA, "PENDIENTE", inicioFuturo());

    como("veterinario", clinicaA, post(ruta(id, "confirmar")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.estado").value("CONFIRMADA"));
    org.assertj.core.api.Assertions.assertThat(
            valor(
                "SELECT count(*) FROM "
                    + clinicaA.esquema()
                    + ".auditoria WHERE actor_keycloak_id = '"
                    + VETERINARIO
                    + "' AND accion = 'CITA_CONFIRMADA' AND entidad_id = "
                    + id
                    + " AND ocurrida_en IS NOT NULL"))
        .isEqualTo("1");
  }

  @Test
  void marca_no_asistio_a_una_cita_confirmada_cuyo_inicio_ya_paso() throws Exception {
    long id = cita(clinicaA, "CONFIRMADA", ZonedDateTime.now(ZONA).minusHours(2));

    como("veterinario", clinicaA, post(ruta(id, "no-asistio")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("NO_ASISTIO"));
  }

  @Test
  void no_marca_no_asistio_antes_de_la_hora_de_inicio() throws Exception {
    long id = cita(clinicaA, "CONFIRMADA", inicioFuturo());

    como("veterinario", clinicaA, post(ruta(id, "no-asistio")))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.success").value(false));
    assertThatEstado(clinicaA, id, "CONFIRMADA");
  }

  @Test
  void solo_pasa_a_atendida_con_una_consulta_cerrada_y_ligada() throws Exception {
    long id = cita(clinicaA, "CONFIRMADA", inicioFuturo());
    ejecuta(
        "INSERT INTO "
            + clinicaA.esquema()
            + ".consulta (mascota_id, cita_id, veterinario_keycloak_id, estado, cerrada_en) "
            + "VALUES (1, "
            + id
            + ", '"
            + VETERINARIO
            + "', 'CERRADA', now())");

    como("veterinario", clinicaA, post(ruta(id, "atender")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("ATENDIDA"));
  }

  @Test
  void rechaza_atender_si_no_hay_consulta_cerrada() throws Exception {
    long id = cita(clinicaA, "CONFIRMADA", inicioFuturo());

    como("veterinario", clinicaA, post(ruta(id, "atender")))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").isNotEmpty())
        .andExpect(jsonPath("$.data").value(org.hamcrest.Matchers.nullValue()));
  }

  @ParameterizedTest
  @CsvSource({
    "CONFIRMADA,confirmar",
    "ATENDIDA,confirmar",
    "PENDIENTE,no-asistio",
    "NO_ASISTIO,no-asistio",
    "CANCELADA,confirmar"
  })
  void rechaza_con_409_transiciones_no_listadas(String estado, String accion) throws Exception {
    long id = cita(clinicaA, estado, inicioFuturo());

    como("veterinario", clinicaA, post(ruta(id, accion)))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").isNotEmpty())
        .andExpect(jsonPath("$.data").value(org.hamcrest.Matchers.nullValue()));
    assertThatEstado(clinicaA, id, estado);
  }

  @Test
  void reprogramar_conserva_el_vinculo_y_el_estado_de_la_cita_original() throws Exception {
    long original = cita(clinicaA, "NO_ASISTIO", ZonedDateTime.now(ZONA).minusHours(2));
    ZonedDateTime nuevoInicio = inicioFuturo();
    String cuerpo =
        """
        {"mascotaId":1,"veterinarioId":%d,"consultorioId":1,"inicio":"%s",
         "duracionMinutos":30,"motivo":"Reprogramada"}"""
            .formatted(veterinarioId(clinicaA), nuevoInicio.toOffsetDateTime());

    String respuesta =
        como(
                "recepcionista",
                clinicaA,
                post(ruta(original, "reprogramar"))
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(cuerpo))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.data.estado").value("PENDIENTE"))
            .andExpect(jsonPath("$.data.reprogramadaDe").value(original))
            .andReturn()
            .getResponse()
            .getContentAsString();
    long nueva = ((Number) com.jayway.jsonpath.JsonPath.read(respuesta, "$.data.id")).longValue();

    assertThatEstado(clinicaA, original, "NO_ASISTIO");
    org.assertj.core.api.Assertions.assertThat(
            valor(
                "SELECT reprogramada_de FROM " + clinicaA.esquema() + ".cita WHERE id = " + nueva))
        .isEqualTo(Long.toString(original));
  }

  @ParameterizedTest
  @CsvSource({"PENDIENTE", "CONFIRMADA"})
  void reprogramar_una_cita_activa_cancela_el_origen_y_libera_su_franja(String estado)
      throws Exception {
    ZonedDateTime inicio = inicioFuturo();
    long original = cita(clinicaA, estado, inicio);
    String cuerpo =
        """
        {"mascotaId":1,"veterinarioId":%d,"consultorioId":1,"inicio":"%s",
         "duracionMinutos":30,"motivo":"Cambio de horario"}"""
            .formatted(veterinarioId(clinicaA), inicio.toOffsetDateTime());

    como(
            "veterinario",
            clinicaA,
            post(ruta(original, "reprogramar"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(cuerpo))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.estado").value("PENDIENTE"))
        .andExpect(jsonPath("$.data.reprogramadaDe").value(original));

    assertThatEstado(clinicaA, original, "CANCELADA");
    org.assertj.core.api.Assertions.assertThat(
            valor(
                "SELECT motivo_cancelacion FROM "
                    + clinicaA.esquema()
                    + ".cita WHERE id = "
                    + original))
        .isEqualTo("Reprogramada");
  }

  @Test
  void cita_de_otra_clinica_no_se_puede_resolver() throws Exception {
    cita(clinicaA, "PENDIENTE", inicioFuturo());
    long deA = cita(clinicaA, "PENDIENTE", inicioFuturo().plusHours(1));

    como("veterinario", clinicaB, post(ruta(deA, "confirmar")))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").value(org.hamcrest.Matchers.nullValue()));
    assertThatEstado(clinicaA, deA, "PENDIENTE");
  }

  @ParameterizedTest
  @CsvSource({"confirmar", "atender", "no-asistio"})
  void solo_veterinario_puede_confirmar_o_resolver(String accion) throws Exception {
    long id =
        cita(clinicaA, "confirmar".equals(accion) ? "PENDIENTE" : "CONFIRMADA", inicioFuturo());

    como("recepcionista", clinicaA, post(ruta(id, accion))).andExpect(status().isForbidden());
  }

  /** «Solo el veterinario asignado»: otro veterinario de la misma clínica no gestiona la cita. */
  @Test
  void otro_veterinario_no_puede_confirmar_ni_atender_una_cita_ajena() throws Exception {
    UUID otro = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000002");
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
            + otro
            + "', "
            + clinicaA.id()
            + ", 'veterinario') ON CONFLICT (keycloak_id, clinica_id, rol) DO NOTHING");
    String tokenOtro = tokens.emitir(otro.toString(), clinicaA.id(), List.of("veterinario"));
    long id = cita(clinicaA, "PENDIENTE", inicioFuturo());

    mockMvc
        .perform(post(ruta(id, "confirmar")).header("Authorization", "Bearer " + tokenOtro))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false));
    assertThatEstado(clinicaA, id, "PENDIENTE");

    ejecuta("UPDATE " + clinicaA.esquema() + ".cita SET estado = 'CONFIRMADA' WHERE id = " + id);
    ejecuta(
        "INSERT INTO "
            + clinicaA.esquema()
            + ".consulta (mascota_id, cita_id, veterinario_keycloak_id, estado, cerrada_en) "
            + "VALUES (1, "
            + id
            + ", '"
            + VETERINARIO
            + "', 'CERRADA', now())");

    mockMvc
        .perform(post(ruta(id, "atender")).header("Authorization", "Bearer " + tokenOtro))
        .andExpect(status().isForbidden());
    assertThatEstado(clinicaA, id, "CONFIRMADA");
  }

  private ResultActions como(
      String rol, ClinicaResponse clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(VETERINARIO.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private static long cita(ClinicaResponse clinica, String estado, ZonedDateTime inicio)
      throws SQLException {
    String columnas =
        "INSERT INTO "
            + clinica.esquema()
            + ".cita (mascota_id, veterinario_id, consultorio_id, tipo, inicio, fin, estado";
    String valores =
        "VALUES (1, "
            + veterinarioId(clinica)
            + ", 1, 'CONSULTORIO', '"
            + inicio.toOffsetDateTime()
            + "', '"
            + inicio.plusMinutes(30).toOffsetDateTime()
            + "', '"
            + estado
            + "'";
    String sql =
        "CANCELADA".equals(estado)
            ? columnas
                + ", cancelada_por, motivo_cancelacion) "
                + valores
                + ", "
                + veterinarioId(clinica)
                + ", 'Cancelada') RETURNING id"
            : columnas + ") " + valores + ") RETURNING id";
    return Long.parseLong(valor(sql));
  }

  private static long veterinarioId(ClinicaResponse clinica) throws SQLException {
    return Long.parseLong(
        valor(
            "SELECT id FROM catalogo.usuario_clinica WHERE keycloak_id = '"
                + VETERINARIO
                + "' AND clinica_id = "
                + clinica.id()
                + " AND rol = 'veterinario'"));
  }

  private static void assertThatEstado(ClinicaResponse clinica, long citaId, String estado)
      throws SQLException {
    org.assertj.core.api.Assertions.assertThat(
            valor("SELECT estado FROM " + clinica.esquema() + ".cita WHERE id = " + citaId))
        .isEqualTo(estado);
  }

  private static String ruta(long id, String accion) {
    return "/api/v1/citas/" + id + "/" + accion;
  }

  private static ZonedDateTime inicioFuturo() {
    return ZonedDateTime.now(ZONA).plusDays(2).withHour(10).withMinute(0).withSecond(0).withNano(0);
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, ZONA.getId(), "Ana", correo);
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection conexion = POSTGRES.createConnection("");
        Statement sentencia = conexion.createStatement()) {
      sentencia.execute(sql);
    }
  }

  private static String valor(String sql) throws SQLException {
    try (Connection conexion = POSTGRES.createConnection("");
        Statement sentencia = conexion.createStatement();
        ResultSet resultado = sentencia.executeQuery(sql)) {
      resultado.next();
      return resultado.getString(1);
    }
  }
}
