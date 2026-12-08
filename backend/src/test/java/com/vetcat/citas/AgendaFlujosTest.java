package com.vetcat.citas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class AgendaFlujosTest {

  private static final UUID CLIENTE_A = UUID.fromString("10000000-0000-0000-0000-000000000001");
  private static final UUID CLIENTE_B = UUID.fromString("10000000-0000-0000-0000-000000000002");
  private static final UUID VETERINARIO = UUID.fromString("20000000-0000-0000-0000-000000000001");
  private static long clinicaA;
  private static long clinicaB;
  private static String esquemaA;
  private static String esquemaB;
  private static long veterinarioIdA;
  private static long veterinarioIdB;

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  @DynamicPropertySource
  static void conexion(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
  }

  @Test
  void solicitudes_concurrentes_no_superan_el_limite_de_tres_pendientes() throws Exception {
    plan(clinicaA, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".horario_consultorio(consultorio_id,dia_semana,inicio,fin) "
            + "VALUES (1,1,'09:00','17:00')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,"
            + "origen,cliente_keycloak_id) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z','PENDIENTE','CLIENTE','"
            + CLIENTE_A
            + "'),"
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T11:00:00Z','2027-01-04T11:30:00Z','PENDIENTE','CLIENTE','"
            + CLIENTE_A
            + "')");
    String cuerpo =
        """
        {"mascotaId":1,"veterinarioId":%d,"tipo":"CONSULTORIO","consultorioId":1,
         "inicio":"2027-01-04T12:00:00Z","duracionMinutos":30}"""
            .formatted(veterinarioIdA);
    CountDownLatch preparadas = new CountDownLatch(2);
    CountDownLatch iniciar = new CountDownLatch(1);
    ExecutorService ejecutores = Executors.newFixedThreadPool(2);
    try {
      java.util.concurrent.Callable<Integer> peticion =
          () -> {
            preparadas.countDown();
            if (!iniciar.await(10, TimeUnit.SECONDS)) {
              throw new IllegalStateException("No se liberó la barrera");
            }
            return mockMvc
                .perform(
                    post("/api/v1/citas/solicitudes")
                        .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(cuerpo))
                .andReturn()
                .getResponse()
                .getStatus();
          };
      Future<Integer> primera = ejecutores.submit(peticion);
      Future<Integer> segunda = ejecutores.submit(peticion);
      assertThat(preparadas.await(10, TimeUnit.SECONDS)).isTrue();
      iniciar.countDown();
      java.util.List<Integer> estados =
          java.util.List.of(primera.get(20, TimeUnit.SECONDS), segunda.get(20, TimeUnit.SECONDS));
      assertThat(estados)
          .containsExactlyInAnyOrder(
              HttpStatus.CREATED.value(), HttpStatus.UNPROCESSABLE_CONTENT.value());
      assertThat(
              texto(
                  "SELECT count(*) FROM "
                      + esquemaA
                      + ".cita WHERE estado='PENDIENTE' "
                      + "AND cliente_keycloak_id='"
                      + CLIENTE_A
                      + "'"))
          .isEqualTo("3");
    } finally {
      ejecutores.shutdownNow();
    }
  }

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @MockitoBean Clock reloj;

  @BeforeAll
  static void migra() throws SQLException {
    try (Connection c = conexion();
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
    try (Connection c = conexion();
        Statement s = c.createStatement()) {
      ResultSet rs =
          s.executeQuery(
              "INSERT INTO catalogo.clinica (nombre,zona_horaria) "
                  + "VALUES ('A','UTC') RETURNING id,esquema");
      rs.next();
      clinicaA = rs.getLong(1);
      esquemaA = rs.getString(2);
    }
    migraEsquema(esquemaA);
    try (Connection c = conexion();
        Statement s = c.createStatement()) {
      ResultSet rs =
          s.executeQuery(
              "INSERT INTO catalogo.clinica (nombre,zona_horaria) "
                  + "VALUES ('B','UTC') RETURNING id,esquema");
      rs.next();
      clinicaB = rs.getLong(1);
      esquemaB = rs.getString(2);
    }
    migraEsquema(esquemaB);
  }

  private static void migraEsquema(String esquema) {
    Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas(esquema, "ext")
        .defaultSchema(esquema)
        .locations("filesystem:../database/migrations/tenant")
        .load()
        .migrate();
  }

  @BeforeEach
  void prepara() throws SQLException {
    org.mockito.Mockito.when(reloj.instant()).thenReturn(Instant.parse("2027-01-01T00:00:00Z"));
    org.mockito.Mockito.when(reloj.getZone()).thenReturn(ZoneOffset.UTC);
    ejecuta(
        "TRUNCATE "
            + esquemaA
            + ".cita,"
            + esquemaA
            + ".solicitud_cancelacion_cita,"
            + esquemaA
            + ".mascota,"
            + esquemaA
            + ".propietario,"
            + esquemaA
            + ".consultorio,"
            + esquemaA
            + ".horario_consultorio,"
            + esquemaA
            + ".horario_veterinario,"
            + esquemaA
            + ".bloqueo_agenda,"
            + esquemaA
            + ".notificacion RESTART IDENTITY CASCADE");
    ejecuta(
        "TRUNCATE "
            + esquemaB
            + ".cita,"
            + esquemaB
            + ".solicitud_cancelacion_cita,"
            + esquemaB
            + ".mascota,"
            + esquemaB
            + ".propietario,"
            + esquemaB
            + ".consultorio,"
            + esquemaB
            + ".horario_consultorio,"
            + esquemaB
            + ".horario_veterinario,"
            + esquemaB
            + ".bloqueo_agenda,"
            + esquemaB
            + ".notificacion RESTART IDENTITY CASCADE");
    // bloqueo_cancela_activas_y_retrocede_si_falla deja un trigger que hace fallar todo cambio de
    // estado de una cita: sin quitarlo, las pruebas que corren después fallan según el orden.
    ejecuta("DROP TRIGGER IF EXISTS fallo_cancelacion ON " + esquemaA + ".cita");
    ejecuta("DELETE FROM catalogo.usuario_clinica");
    ejecuta("UPDATE catalogo.clinica SET plan_id=NULL");
    veterinarioIdA =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) "
                    + "VALUES ('"
                    + VETERINARIO
                    + "',"
                    + clinicaA
                    + ",'veterinario') RETURNING id"));
    veterinarioIdB =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) "
                    + "VALUES ('"
                    + VETERINARIO
                    + "',"
                    + clinicaB
                    + ",'veterinario') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) "
            + "VALUES ('"
            + CLIENTE_A
            + "',"
            + clinicaA
            + ",'cliente'),"
            + "('"
            + CLIENTE_B
            + "',"
            + clinicaB
            + ",'cliente')");
    // La agenda de pruebas abre el horario del veterinario todos los días: las citas de estos
    // flujos no prueban el límite de CON-006, que tiene sus propias pruebas.
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".horario_veterinario (veterinario_id, dia_semana, inicio, fin) "
            + "SELECT "
            + veterinarioIdA
            + ", d, '00:00', '23:59' FROM generate_series(1, 7) d");
    ejecuta(
        "INSERT INTO "
            + esquemaB
            + ".horario_veterinario (veterinario_id, dia_semana, inicio, fin) "
            + "SELECT "
            + veterinarioIdB
            + ", d, '00:00', '23:59' FROM generate_series(1, 7) d");
  }

  private void plan(long clinica, boolean portal, boolean domicilio) throws SQLException {
    long plan =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.plan(nombre) VALUES ('Plan "
                    + System.nanoTime()
                    + "') RETURNING id"));
    if (portal) {
      ejecuta(
          "INSERT INTO catalogo.plan_funcion(plan_id,funcion) VALUES ("
              + plan
              + ", 'portal_cliente')");
    }
    if (domicilio) {
      ejecuta(
          "INSERT INTO catalogo.plan_funcion(plan_id,funcion) VALUES ("
              + plan
              + ", 'visitas_domicilio')");
    }
    ejecuta("UPDATE catalogo.clinica SET plan_id=" + plan + " WHERE id=" + clinica);
  }

  private void mascota(long clinica, String esquema, UUID cliente, String nombre)
      throws SQLException {
    ejecuta(
        "INSERT INTO " + esquema + ".propietario(nombre,telefono) VALUES ('" + nombre + "','555')");
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".mascota(propietario_id,nombre,especie) VALUES (1,'"
            + nombre
            + "','GATO')");
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".vinculacion_portal(propietario_id,keycloak_id) VALUES (1,'"
            + cliente
            + "')");
  }

  private String token(UUID usuario, long clinica, String rol) {
    return "Bearer " + tokens.emitir(usuario.toString(), clinica, List.of(rol));
  }

  @Test
  void solicitud_limite_plan_propiedad_y_multitenencia() throws Exception {
    plan(clinicaA, false, false);
    plan(clinicaB, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    mockMvc
        .perform(
            post("/api/v1/citas/solicitudes")
                .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"mascotaId\":1,\"veterinarioId\":"
                        + veterinarioIdA
                        + ",\"tipo\":\"CONSULTORIO\","
                        + "\"consultorioId\":1,\"inicio\":\"2027-01-04T10:00:00Z\","
                        + "\"duracionMinutos\":30}"))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.message", containsString("portal_cliente")));
    plan(clinicaA, true, false);
    plan(clinicaB, true, false);
    mascota(clinicaB, esquemaB, CLIENTE_B, "Milo");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".horario_consultorio(consultorio_id,dia_semana,inicio,fin) "
            + "VALUES (1,1,'09:00','17:00')");

    String cita =
        """
        {"mascotaId":1,"veterinarioId":%d,"tipo":"CONSULTORIO","consultorioId":1,
         "inicio":"2027-01-04T10:00:00Z","duracionMinutos":30}"""
            .formatted(veterinarioIdA);
    for (int i = 0; i < 3; i++) {
      mockMvc
          .perform(
              post("/api/v1/citas/solicitudes")
                  .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                  .contentType(MediaType.APPLICATION_JSON)
                  .content(cita.replace("10:", "1" + i + ":")))
          .andExpect(status().isCreated());
    }
    mockMvc
        .perform(
            post("/api/v1/citas/solicitudes")
                .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(cita.replace("10:", "14:")))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.message", containsString("máximo de 3")));
    mockMvc
        .perform(
            post("/api/v1/citas/solicitudes")
                .header("Authorization", token(CLIENTE_A, clinicaB, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(cita))
        .andExpect(status().isNotFound());
  }

  /**
   * Una cita que registró el personal no lleva el cliente: la propiedad sale de la vinculación de
   * la mascota. El dueño puede pedir su cancelación; otro cliente de la clínica no la ve (#361).
   */
  @Test
  void el_cliente_cancela_una_cita_que_registro_el_personal_para_su_mascota() throws Exception {
    plan(clinicaA, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) "
            + "VALUES (1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','PERSONAL')");
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) VALUES ('"
            + CLIENTE_B
            + "',"
            + clinicaA
            + ",'cliente')");

    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(CLIENTE_B, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No es mía\"}"))
        .andExpect(status().isNotFound());
    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No puedo asistir\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("PENDIENTE"));
  }

  @Test
  void cancelacion_controlada_y_resolucion_idempotente() throws Exception {
    plan(clinicaA, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,"
            + "origen,cliente_keycloak_id) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','CLIENTE','"
            + CLIENTE_A
            + "')");
    org.mockito.Mockito.when(reloj.instant()).thenReturn(Instant.parse("2027-01-04T05:01:00Z"));
    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No puedo asistir\"}"))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.message", containsString("5 horas")));

    org.mockito.Mockito.when(reloj.instant()).thenReturn(Instant.parse("2027-01-04T05:00:00Z"));
    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(CLIENTE_A, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No puedo asistir\"}"))
        .andExpect(status().isOk());
    UUID otroVeterinario = UUID.fromString("20000000-0000-0000-0000-000000000002");
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) "
            + "VALUES ('"
            + otroVeterinario
            + "',"
            + clinicaA
            + ",'veterinario')");
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/aprobar")
                .header("Authorization", token(otroVeterinario, clinicaA, "veterinario")))
        .andExpect(status().isForbidden());
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/rechazar")
                .header("Authorization", token(otroVeterinario, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No corresponde\"}"))
        .andExpect(status().isForbidden());
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/aprobar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk());
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/aprobar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk());
    assertThat(texto("SELECT estado FROM " + esquemaA + ".cita WHERE id=1")).isEqualTo("CANCELADA");
  }

  /** Cita confirmada del cliente A en la agenda del veterinario A, con su mascota y consultorio. */
  private void citaConfirmadaDelClienteA() throws SQLException {
    plan(clinicaA, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,"
            + "origen,cliente_keycloak_id) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','CLIENTE','"
            + CLIENTE_A
            + "')");
  }

  private void pideCancelar(UUID cliente) throws Exception {
    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(cliente, clinicaA, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No puedo asistir\"}"))
        .andExpect(status().isOk());
  }

  /**
   * El veterinario ve sus solicitudes pendientes; el personal cancela con motivo obligatorio y la
   * solicitud se cierra como aprobada (AGE-007, AGE-009).
   */
  @Test
  void el_personal_cancela_con_motivo_y_cierra_la_solicitud_pendiente() throws Exception {
    citaConfirmadaDelClienteA();
    pideCancelar(CLIENTE_A);
    UUID otroVeterinario = UUID.fromString("20000000-0000-0000-0000-000000000002");
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id,clinica_id,rol) VALUES ('"
            + otroVeterinario
            + "',"
            + clinicaA
            + ",'veterinario')");

    mockMvc
        .perform(
            get("/api/v1/citas/solicitudes-cancelacion")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].motivo").value("No puedo asistir"))
        .andExpect(jsonPath("$.data[0].cita.id").value(1))
        .andExpect(jsonPath("$.data[0].cita.estado").value("CONFIRMADA"));
    mockMvc
        .perform(
            get("/api/v1/citas/solicitudes-cancelacion")
                .header("Authorization", token(otroVeterinario, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));

    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\" \"}"))
        .andExpect(status().isUnprocessableEntity());
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelar")
                .header("Authorization", token(otroVeterinario, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No es mía\"}"))
        .andExpect(status().isForbidden());
    assertThat(texto("SELECT estado FROM " + esquemaA + ".cita WHERE id=1"))
        .isEqualTo("CONFIRMADA");

    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Emergencia en quirófano\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("CANCELADA"));
    assertThat(texto("SELECT motivo_cancelacion FROM " + esquemaA + ".cita WHERE id=1"))
        .isEqualTo("Emergencia en quirófano");
    assertThat(texto("SELECT estado FROM " + esquemaA + ".solicitud_cancelacion_cita"))
        .isEqualTo("APROBADA");
    assertThat(String.join("\n", avisos(esquemaA)))
        .contains("CITA_CANCELADA:1", "SOLICITUD_RESUELTA:1")
        .contains("Motivo: La clínica canceló la cita");
    mockMvc
        .perform(
            get("/api/v1/citas/solicitudes-cancelacion")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(jsonPath("$.data.length()").value(0));

    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Otra vez\"}"))
        .andExpect(status().isConflict());
  }

  /**
   * Tras un rechazo el cliente puede volver a pedir, y la nueva solicitud se resuelve sin error.
   */
  @Test
  void la_solicitud_nueva_tras_un_rechazo_se_puede_aprobar() throws Exception {
    citaConfirmadaDelClienteA();
    pideCancelar(CLIENTE_A);
    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/rechazar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Ya está pagada\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("RECHAZADA"));
    pideCancelar(CLIENTE_A);

    mockMvc
        .perform(
            post("/api/v1/citas/1/cancelacion/aprobar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("APROBADA"));
    assertThat(texto("SELECT estado FROM " + esquemaA + ".cita WHERE id=1")).isEqualTo("CANCELADA");
  }

  @Test
  void bloqueo_cancela_activas_y_retrocede_si_falla() throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) "
            + "VALUES (1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','PERSONAL')");
    ejecuta(
        "CREATE OR REPLACE FUNCTION "
            + esquemaA
            + ".fallar_cancelacion() RETURNS trigger AS $$ "
            + "BEGIN RAISE EXCEPTION 'fallo controlado'; END $$ LANGUAGE plpgsql");
    ejecuta(
        "CREATE TRIGGER fallo_cancelacion BEFORE UPDATE OF estado ON "
            + esquemaA
            + ".cita FOR EACH ROW EXECUTE FUNCTION "
            + esquemaA
            + ".fallar_cancelacion()");
    assertThatThrownBy(
            () ->
                mockMvc.perform(
                    post("/api/v1/bloqueos")
                        .header(
                            "Authorization",
                            "Bearer "
                                + tokens.emitir(
                                    VETERINARIO.toString(), clinicaA, List.of("veterinario")))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(
                            "{\"veterinarioId\":"
                                + veterinarioIdA
                                + ",\"inicio\":\"2027-01-04T09:00:00Z\","
                                + "\"fin\":\"2027-01-04T11:00:00Z\",\"motivo\":\"Mantenimiento\"}")))
        .hasStackTraceContaining("fallo controlado");
    assertThat(texto("SELECT count(*) FROM " + esquemaA + ".bloqueo_agenda")).isEqualTo("0");
    assertThat(texto("SELECT estado FROM " + esquemaA + ".cita WHERE id=1"))
        .isEqualTo("CONFIRMADA");
  }

  @Test
  void domicilio_requiere_plan_direccion_y_se_lee() throws Exception {
    plan(clinicaA, true, true);
    plan(clinicaB, true, false);
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    mascota(clinicaB, esquemaB, CLIENTE_B, "Milo");
    mockMvc
        .perform(
            post("/api/v1/citas")
                .header(
                    "Authorization",
                    "Bearer "
                        + tokens.emitir(VETERINARIO.toString(), clinicaA, List.of("clinica_admin")))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"mascotaId\":1,\"veterinarioId\":"
                        + veterinarioIdA
                        + ",\"tipo\":\"DOMICILIO\","
                        + "\"direccion\":\"Calle 1\",\"inicio\":\"2027-01-04T10:00:00Z\","
                        + "\"duracionMinutos\":30}"))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.tipo").value("DOMICILIO"))
        .andExpect(jsonPath("$.data.direccion").value("Calle 1"));
    mockMvc
        .perform(
            post("/api/v1/citas")
                .header(
                    "Authorization",
                    "Bearer "
                        + tokens.emitir(VETERINARIO.toString(), clinicaB, List.of("veterinario")))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"mascotaId\":1,\"veterinarioId\":"
                        + veterinarioIdB
                        + ",\"tipo\":\"DOMICILIO\","
                        + "\"direccion\":\"Calle 2\",\"inicio\":\"2027-01-04T10:00:00Z\","
                        + "\"duracionMinutos\":30}"))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.message", containsString("visitas_domicilio")));
  }

  /** Agenda y bandeja muestran los nombres de la clínica del token, nunca los de otra (#440). */
  @Test
  void la_agenda_muestra_los_nombres_y_solo_los_de_su_clinica() throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    mascota(clinicaB, esquemaB, CLIENTE_B, "Milo");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta("INSERT INTO " + esquemaB + ".consultorio(nombre) VALUES ('Norte')");
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dra. Ana' WHERE id=" + veterinarioIdA);
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dr. Beto' WHERE id=" + veterinarioIdB);
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) "
            + "VALUES (1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z','PENDIENTE','PERSONAL')");
    ejecuta(
        "INSERT INTO "
            + esquemaB
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) "
            + "VALUES (1,"
            + veterinarioIdB
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z','PENDIENTE','PERSONAL')");

    mockMvc
        .perform(
            get("/api/v1/citas")
                .param("desde", "2027-01-04T00:00:00")
                .param("hasta", "2027-01-05T00:00:00")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data[0].consultorioNombre").value("Central"))
        .andExpect(jsonPath("$.data[0].veterinarioNombre").value("Dra. Ana"));

    mockMvc
        .perform(
            get("/api/v1/citas")
                .param("desde", "2027-01-04T00:00:00")
                .param("hasta", "2027-01-05T00:00:00")
                .header("Authorization", token(VETERINARIO, clinicaB, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Milo"))
        .andExpect(jsonPath("$.data[0].consultorioNombre").value("Norte"))
        .andExpect(jsonPath("$.data[0].veterinarioNombre").value("Dr. Beto"));
  }

  @Test
  void la_bandeja_de_cancelaciones_muestra_los_tres_nombres_y_respeta_la_clinica()
      throws Exception {
    citaConfirmadaDelClienteA();
    pideCancelar(CLIENTE_A);
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dra. Ana' WHERE id=" + veterinarioIdA);
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dr. Beto' WHERE id=" + veterinarioIdB);

    mockMvc
        .perform(
            get("/api/v1/citas/solicitudes-cancelacion")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].cita.mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data[0].cita.consultorioNombre").value("Central"))
        .andExpect(jsonPath("$.data[0].cita.veterinarioNombre").value("Dra. Ana"));

    mockMvc
        .perform(
            get("/api/v1/citas/solicitudes-cancelacion")
                .header("Authorization", token(VETERINARIO, clinicaB, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void sin_nombre_guardado_la_agenda_devuelve_el_campo_nulo() throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) "
            + "VALUES (1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z','PENDIENTE','PERSONAL')");

    mockMvc
        .perform(
            get("/api/v1/citas")
                .param("desde", "2027-01-04T00:00:00")
                .param("hasta", "2027-01-05T00:00:00")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[0].veterinarioNombre").value(nullValue()));
  }

  @Test
  void el_listado_de_veterinarios_trae_el_nombre_de_su_clinica() throws Exception {
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dra. Ana' WHERE id=" + veterinarioIdA);
    ejecuta("UPDATE catalogo.usuario_clinica SET nombre='Dr. Beto' WHERE id=" + veterinarioIdB);

    mockMvc
        .perform(
            get("/api/v1/veterinarios")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(veterinarioIdA))
        .andExpect(jsonPath("$.data[0].nombre").value("Dra. Ana"));
  }

  /**
   * Un bloqueo cancela la cita y avisa una vez a la cuenta vinculada, con texto general: ni el
   * motivo ni la mascota salen del aviso. La otra clínica no recibe nada.
   */
  @Test
  void el_bloqueo_avisa_al_cliente_vinculado_una_vez_y_sin_datos_clinicos() throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    mascota(clinicaB, esquemaB, CLIENTE_B, "Milo");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','PERSONAL')");
    mockMvc
        .perform(
            post("/api/v1/bloqueos")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"veterinarioId\":"
                        + veterinarioIdA
                        + ",\"inicio\":\"2027-01-04T09:00:00Z\","
                        + "\"fin\":\"2027-01-04T11:00:00Z\",\"motivo\":\"Cirugía de Luna\"}"))
        .andExpect(status().isCreated());

    assertThat(avisos(esquemaA))
        .containsExactly(
            CLIENTE_A
                + "|CITA|Cita cancelada|Tu cita fue cancelada por un bloqueo de la agenda."
                + " Mascota: Luna. Fecha de la cita: 04/01/2027 10:00."
                + " Motivo: Cirugía de Luna.|cita|1|CITA_CANCELADA_POR_BLOQUEO:1");
    assertThat(avisos(esquemaB)).isEmpty();
  }

  /**
   * Un bloqueo cancela dos citas: la del propietario con cuenta vinculada se avisa y la del
   * propietario sin cuenta queda marcada como "sin notificar" para que la clínica llame. La
   * vinculación es del esquema de su clínica: el propietario 1 de la clínica B no hereda la cuenta
   * que el propietario 1 tiene en la clínica A (#541).
   */
  @Test
  void el_bloqueo_marca_sin_notificar_las_citas_sin_cuenta_vinculada_y_no_la_hereda_otra_clinica()
      throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".propietario(nombre,telefono) VALUES ('Ana','556')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".mascota(propietario_id,nombre,especie) VALUES (2,'Milo','PERRO')");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','PERSONAL'),"
            + "(2,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T11:00:00Z','2027-01-04T11:30:00Z',"
            + "'CONFIRMADA','PERSONAL')");

    mockMvc
        .perform(
            post("/api/v1/bloqueos")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"veterinarioId\":"
                        + veterinarioIdA
                        + ",\"inicio\":\"2027-01-04T09:00:00Z\","
                        + "\"fin\":\"2027-01-04T12:00:00Z\",\"motivo\":\"Cirugía\"}"))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.citas.length()").value(2))
        .andExpect(jsonPath("$.data.citas[0].mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data.citas[0].sinNotificar").value(false))
        .andExpect(jsonPath("$.data.citas[1].mascotaNombre").value("Milo"))
        .andExpect(jsonPath("$.data.citas[1].sinNotificar").value(true));
    assertThat(avisos(esquemaA)).hasSize(1);
    assertThat(avisos(esquemaA).getFirst()).startsWith(CLIENTE_A.toString());

    mockMvc
        .perform(
            get("/api/v1/bloqueos")
                .param("desde", "2027-01-04T00:00:00Z")
                .param("hasta", "2027-01-05T00:00:00Z")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].citas[0].sinNotificar").value(false))
        .andExpect(jsonPath("$.data[0].citas[1].sinNotificar").value(true));

    ejecuta("INSERT INTO " + esquemaB + ".propietario(nombre,telefono) VALUES ('Otra','557')");
    ejecuta(
        "INSERT INTO "
            + esquemaB
            + ".mascota(propietario_id,nombre,especie) VALUES (1,'Nube','GATO')");
    ejecuta("INSERT INTO " + esquemaB + ".consultorio(nombre) VALUES ('Norte')");
    ejecuta(
        "INSERT INTO "
            + esquemaB
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) VALUES "
            + "(1,"
            + veterinarioIdB
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'CONFIRMADA','PERSONAL')");
    mockMvc
        .perform(
            post("/api/v1/bloqueos")
                .header("Authorization", token(VETERINARIO, clinicaB, "veterinario"))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"veterinarioId\":"
                        + veterinarioIdB
                        + ",\"inicio\":\"2027-01-04T09:00:00Z\","
                        + "\"fin\":\"2027-01-04T12:00:00Z\",\"motivo\":\"Cirugía\"}"))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.citas.length()").value(1))
        .andExpect(jsonPath("$.data.citas[0].sinNotificar").value(true));
    assertThat(avisos(esquemaB)).isEmpty();
  }

  /**
   * La solicitud del cliente avisa al veterinario asignado; el reintento devuelve la misma
   * solicitud y no crea otro aviso. El id de la referencia no autoriza a otra clínica.
   */
  @Test
  void la_solicitud_avisa_al_veterinario_una_vez_y_no_abre_el_destino_a_otra_clinica()
      throws Exception {
    citaConfirmadaDelClienteA();
    plan(clinicaB, true, false);
    pideCancelar(CLIENTE_A);
    pideCancelar(CLIENTE_A);

    assertThat(avisos(esquemaA))
        .containsExactly(
            VETERINARIO
                + "|SOLICITUD|Solicitud por revisar|Tienes una solicitud de cancelación por revisar."
                + " Mascota: Luna. Fecha de la cita: 04/01/2027 10:00."
                + "|solicitud_cancelacion|1|SOLICITUD_PENDIENTE:1");
    assertThat(avisos(esquemaB)).isEmpty();

    mockMvc
        .perform(
            post("/api/v1/citas/1/solicitud-cancelacion")
                .header("Authorization", token(CLIENTE_B, clinicaB, "cliente"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No es mía\"}"))
        .andExpect(status().isNotFound());
  }

  /** El resultado avisa al cliente que la pidió y el segundo intento no duplica el aviso. */
  @Test
  void el_resultado_de_la_solicitud_avisa_una_vez_al_cliente() throws Exception {
    citaConfirmadaDelClienteA();
    pideCancelar(CLIENTE_A);
    for (int vez = 0; vez < 2; vez++) {
      mockMvc
          .perform(
              post("/api/v1/citas/1/cancelacion/aprobar")
                  .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
          .andExpect(status().isOk());
    }

    assertThat(
            avisos(esquemaA).stream()
                .filter(fila -> fila.startsWith(CLIENTE_A.toString()))
                .toList())
        .containsExactly(
            CLIENTE_A
                + "|SOLICITUD|Solicitud resuelta|Tu solicitud de cancelación fue resuelta."
                + " Resultado: APROBADA. Motivo: Cancelación aprobada."
                + "|solicitud_cancelacion|1|SOLICITUD_RESUELTA:1");
  }

  /** Confirmar la cita también avisa al cliente vinculado, con la cita como referencia. */
  @Test
  void confirmar_avisa_al_cliente_de_la_cita() throws Exception {
    mascota(clinicaA, esquemaA, CLIENTE_A, "Luna");
    ejecuta("INSERT INTO " + esquemaA + ".consultorio(nombre) VALUES ('Central')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".cita(mascota_id,veterinario_id,tipo,consultorio_id,inicio,fin,estado,origen) VALUES "
            + "(1,"
            + veterinarioIdA
            + ",'CONSULTORIO',1,'2027-01-04T10:00:00Z','2027-01-04T10:30:00Z',"
            + "'PENDIENTE','PERSONAL')");
    mockMvc
        .perform(
            post("/api/v1/citas/1/confirmar")
                .header("Authorization", token(VETERINARIO, clinicaA, "veterinario")))
        .andExpect(status().isOk());

    assertThat(avisos(esquemaA))
        .containsExactly(
            CLIENTE_A
                + "|CITA|Cita confirmada|Tu cita fue confirmada."
                + " Mascota: Luna. Estado: CONFIRMADA.|cita|1|CITA_CONFIRMADA:1");
  }

  private static Connection conexion() throws SQLException {
    return DriverManager.getConnection(
        POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword());
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String texto(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }

  /** Avisos del esquema como filas legibles: usuario, tipo, título, texto, referencia y clave. */
  private static List<String> avisos(String esquema) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        ResultSet rs =
            s.executeQuery(
                "SELECT usuario_keycloak_id::text || '|' || tipo || '|' || titulo || '|' || texto"
                    + " || '|' || coalesce(referencia_tipo, '') || '|'"
                    + " || coalesce(referencia_id::text, '') || '|' || coalesce(clave_dedupe, '')"
                    + " FROM "
                    + esquema
                    + ".notificacion ORDER BY id")) {
      List<String> filas = new java.util.ArrayList<>();
      while (rs.next()) {
        filas.add(rs.getString(1));
      }
      return filas;
    }
  }

  private static String valor(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }
}
