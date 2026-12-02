package com.vetcat.propietarios;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.mascotas.service.ConsultaCitasFuturas;
import com.vetcat.mascotas.service.ConsultaCitasFuturas.CitaFutura;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Baja y reactivación de propietarios y mascotas con dos clínicas reales (PRO-004 y PRO-007):
 * aislamiento, autorización por rol, citas futuras y concurrencia.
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
class BajasTest {

  private static final String BAJA_PROPIETARIO = "/api/v1/propietarios/1/baja";
  private static final String ALTA_PROPIETARIO = "/api/v1/propietarios/1/reactivar";
  private static final String BAJA_MASCOTA = "/api/v1/mascotas/1/baja";
  private static final String ALTA_MASCOTA = "/api/v1/mascotas/1/reactivar";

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

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @MockitoBean ConsultaCitasFuturas citas;
  @MockitoBean Clock reloj;

  /** Cada clínica empieza con el propietario 1 y sus mascotas 1 y 2, todo activo. */
  @BeforeEach
  void preparaDosClinicas() throws SQLException {
    when(reloj.instant()).thenAnswer(llamada -> Instant.now());
    when(reloj.getZone()).thenReturn(ZoneOffset.UTC);
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
    }
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB)) {
      ejecuta(
          """
          TRUNCATE %1$s.mascota, %1$s.propietario RESTART IDENTITY CASCADE;
          INSERT INTO %1$s.propietario (nombre, telefono) VALUES ('Ana', '5511111111');
          INSERT INTO %1$s.mascota (propietario_id, nombre, especie)
              VALUES (1, 'Luna', 'GATO'), (1, 'Max', 'PERRO')
          """
              .formatted(clinica.esquema()));
    }
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  /** Estado del propietario y de sus mascotas, en orden: {@code t} activo, {@code f} inactivo. */
  private static String estado(ClinicaResponse clinica) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs =
            s.executeQuery(
                """
                SELECT (SELECT activo::int FROM %1$s.propietario WHERE id = 1)
                    || '-' || (SELECT string_agg(activo::int::text, '' ORDER BY id)
                        FROM %1$s.mascota)
                """
                    .formatted(clinica.esquema()))) {
      rs.next();
      return rs.getString(1);
    }
  }

  private ResultActions como(
      String rol, ClinicaResponse clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir("usuario-1", clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private ResultActions admin(String ruta) throws Exception {
    return como("clinica_admin", clinicaA, post(ruta));
  }

  @Test
  void la_baja_del_propietario_arrastra_a_sus_mascotas_y_conserva_los_datos() throws Exception {
    admin(BAJA_PROPIETARIO)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.activo").value(false))
        .andExpect(jsonPath("$.data.nombre").value("Ana"))
        .andExpect(jsonPath("$.data.mascotas").isEmpty());

    assertThat(estado(clinicaA)).isEqualTo("0-00");
    assertThat(estado(clinicaB)).as("la otra clínica no cambia").isEqualTo("1-11");
  }

  @Test
  void reactivar_al_propietario_no_reactiva_sus_mascotas_que_vuelven_una_por_una()
      throws Exception {
    admin(BAJA_PROPIETARIO).andExpect(status().isOk());

    admin(ALTA_PROPIETARIO)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.activo").value(true))
        .andExpect(jsonPath("$.data.mascotas").isEmpty());
    assertThat(estado(clinicaA)).isEqualTo("1-00");

    admin(ALTA_MASCOTA).andExpect(status().isOk()).andExpect(jsonPath("$.data.activo").value(true));
    assertThat(estado(clinicaA)).isEqualTo("1-10");
  }

  @Test
  void no_se_reactiva_una_mascota_con_el_propietario_inactivo() throws Exception {
    admin(BAJA_PROPIETARIO).andExpect(status().isOk());

    admin(ALTA_MASCOTA)
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").isEmpty());

    assertThat(estado(clinicaA)).isEqualTo("0-00");
  }

  @Test
  void la_baja_de_una_mascota_no_toca_al_propietario_ni_a_las_demas() throws Exception {
    admin(BAJA_MASCOTA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.activo").value(false));

    assertThat(estado(clinicaA)).isEqualTo("1-01");
    assertThat(estado(clinicaB)).isEqualTo("1-11");
  }

  @Test
  void repetir_una_baja_o_reactivar_algo_activo_responde_200_sin_cambios() throws Exception {
    admin(ALTA_PROPIETARIO).andExpect(status().isOk());
    admin(ALTA_MASCOTA).andExpect(status().isOk());
    assertThat(estado(clinicaA)).isEqualTo("1-11");

    admin(BAJA_MASCOTA).andExpect(status().isOk());
    admin(BAJA_MASCOTA).andExpect(status().isOk());
    admin(BAJA_PROPIETARIO).andExpect(status().isOk());
    admin(BAJA_PROPIETARIO).andExpect(status().isOk());
    assertThat(estado(clinicaA)).isEqualTo("0-00");
  }

  @Test
  void con_citas_futuras_las_lista_y_no_da_de_baja() throws Exception {
    Instant ahora = Instant.now().truncatedTo(ChronoUnit.SECONDS);
    when(reloj.instant()).thenReturn(ahora);
    Instant inicio = Instant.parse("2030-01-15T16:00:00Z");
    when(citas.deMascotas(any(), any())).thenReturn(List.of(new CitaFutura(7, 1, inicio)));
    String mensaje =
        "Hay citas futuras; cancélalas antes de dar de baja: cita 7 (2030-01-15T16:00:00Z)";

    admin(BAJA_PROPIETARIO)
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.message").value(mensaje));
    verify(citas).deMascotas(Set.of(1L, 2L), ahora);

    admin(BAJA_MASCOTA)
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.message").value(mensaje));
    verify(citas).deMascotas(Set.of(1L), ahora);

    assertThat(estado(clinicaA)).isEqualTo("1-11");
  }

  @Test
  void reactivar_una_mascota_respeta_el_limite_del_plan() throws Exception {
    ejecuta(
        """
        WITH plan AS (INSERT INTO catalogo.plan (nombre) VALUES ('Una mascota %1$d') RETURNING id),
        limite AS (INSERT INTO catalogo.plan_limite (plan_id, recurso, maximo)
            SELECT id, 'mascotas', 1 FROM plan)
        UPDATE catalogo.clinica SET plan_id = (SELECT id FROM plan) WHERE id = %1$d
        """
            .formatted(clinicaA.id()));
    try {
      admin(ALTA_MASCOTA).andExpect(status().isOk());
      admin(BAJA_MASCOTA).andExpect(status().isOk());

      admin(ALTA_MASCOTA).andExpect(status().is(422));

      assertThat(estado(clinicaA)).isEqualTo("1-01");
    } finally {
      ejecuta("UPDATE catalogo.clinica SET plan_id = NULL WHERE id = " + clinicaA.id());
    }
  }

  @ParameterizedTest
  @ValueSource(strings = {BAJA_PROPIETARIO, ALTA_PROPIETARIO, BAJA_MASCOTA, ALTA_MASCOTA})
  void sin_token_responde_401(String ruta) throws Exception {
    mockMvc.perform(post(ruta)).andExpect(status().isUnauthorized());

    assertThat(estado(clinicaA)).isEqualTo("1-11");
  }

  @ParameterizedTest
  @ValueSource(strings = {"recepcionista", "veterinario", "cliente", "super_admin"})
  void solo_el_administrador_de_la_clinica_da_de_baja_y_reactiva(String rol) throws Exception {
    for (String ruta : List.of(BAJA_PROPIETARIO, BAJA_MASCOTA)) {
      como(rol, clinicaA, post(ruta)).andExpect(status().isForbidden());
    }
    assertThat(estado(clinicaA)).isEqualTo("1-11");

    admin(BAJA_PROPIETARIO).andExpect(status().isOk());
    for (String ruta : List.of(ALTA_PROPIETARIO, ALTA_MASCOTA)) {
      como(rol, clinicaA, post(ruta)).andExpect(status().isForbidden());
    }
    assertThat(estado(clinicaA)).isEqualTo("0-00");
  }

  @Test
  void un_identificador_que_solo_existe_en_otra_clinica_es_no_encontrado() throws Exception {
    ejecuta(
        """
        TRUNCATE %1$s.mascota, %1$s.propietario RESTART IDENTITY CASCADE
        """
            .formatted(clinicaB.esquema()));

    for (String ruta : List.of(BAJA_PROPIETARIO, ALTA_PROPIETARIO, BAJA_MASCOTA, ALTA_MASCOTA)) {
      como("clinica_admin", clinicaB, post(ruta)).andExpect(status().isNotFound());
    }

    assertThat(estado(clinicaA)).isEqualTo("1-11");
  }

  /** Un alta en curso retiene al propietario: la baja espera y se lleva también a la nueva. */
  @Test
  void la_baja_del_propietario_espera_a_un_alta_en_curso_y_se_lleva_la_mascota_nueva()
      throws Exception {
    String esquema = clinicaA.esquema();
    int respuesta =
        mientrasOtraTransaccion(
            """
            SELECT id FROM %1$s.propietario WHERE id = 1 FOR SHARE;
            INSERT INTO %1$s.mascota (propietario_id, nombre, especie) VALUES (1, 'Nube', 'AVE')
            """
                .formatted(esquema),
            post(BAJA_PROPIETARIO));

    assertThat(respuesta).isEqualTo(200);
    assertThat(estado(clinicaA)).isEqualTo("0-000");
  }

  /** Es el candado que toma el alta de una cita. */
  @Test
  void la_baja_de_una_mascota_espera_a_quien_retiene_a_su_propietario() throws Exception {
    int respuesta =
        mientrasOtraTransaccion(
            "SELECT id FROM %s.propietario WHERE id = 1 FOR SHARE".formatted(clinicaA.esquema()),
            post(BAJA_MASCOTA));

    assertThat(respuesta).isEqualTo(200);
    assertThat(estado(clinicaA)).isEqualTo("1-01");
  }

  @Test
  void editar_a_un_propietario_durante_su_baja_no_lo_reactiva() throws Exception {
    int respuesta =
        mientrasOtraTransaccion(
            "UPDATE %s.propietario SET activo = false".formatted(clinicaA.esquema()),
            put("/api/v1/propietarios/1")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre": "Ana María", "telefono": "5511111111"}"""));

    assertThat(respuesta).isEqualTo(200);
    assertThat(estado(clinicaA)).startsWith("0-");
  }

  @Test
  void editar_una_mascota_durante_su_baja_no_la_reactiva() throws Exception {
    int respuesta =
        mientrasOtraTransaccion(
            "UPDATE %s.mascota SET activo = false WHERE id = 1".formatted(clinicaA.esquema()),
            put("/api/v1/mascotas/1")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    """
                    {"nombre": "Lunita", "especie": "GATO"}"""));

    assertThat(respuesta).isEqualTo(200);
    assertThat(estado(clinicaA)).isEqualTo("1-01");
  }

  /**
   * Abre una transacción con {@code sql}, lanza la petición, comprueba que espera y confirma.
   *
   * @return el estado HTTP de la petición
   */
  private int mientrasOtraTransaccion(String sql, MockHttpServletRequestBuilder peticion)
      throws Exception {
    ExecutorService ejecutor = Executors.newSingleThreadExecutor();
    try (Connection otra = POSTGRES.createConnection("");
        Statement s = otra.createStatement()) {
      otra.setAutoCommit(false);
      s.execute(sql);
      Future<Integer> respuesta =
          ejecutor.submit(
              () ->
                  como("clinica_admin", clinicaA, peticion).andReturn().getResponse().getStatus());
      assertThatThrownBy(() -> respuesta.get(2, TimeUnit.SECONDS))
          .as("la petición no puede terminar mientras la otra transacción sigue abierta")
          .isInstanceOf(TimeoutException.class);
      otra.commit();
      return respuesta.get(30, TimeUnit.SECONDS);
    } finally {
      ejecutor.shutdownNow();
    }
  }
}
