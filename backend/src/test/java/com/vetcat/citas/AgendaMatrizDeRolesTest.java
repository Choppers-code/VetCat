package com.vetcat.citas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Stream;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Matriz de roles de la agenda, con datos reales (#201).
 *
 * <p>Cada operación de la agenda se prueba con los cinco roles y sin token. Un rol permitido nunca
 * recibe 401 ni 403 (puede recibir otro error de negocio, que no es lo que se prueba aquí); uno no
 * permitido recibe 403 con el sobre y los datos no cambian. Si se quita un {@code @PreAuthorize},
 * algún rol que debía recibir 403 entra y la prueba falla. Además, cada endpoint de {@code
 * com.vetcat.citas} tiene que estar en la matriz, y se prueba el aislamiento entre clínicas y el
 * filtro por veterinario.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class AgendaMatrizDeRolesTest {

  private static final UUID VETERINARIO = UUID.fromString("30000000-0000-0000-0000-000000000001");
  private static final UUID OTRO_VETERINARIO =
      UUID.fromString("30000000-0000-0000-0000-000000000002");
  private static final UUID VETERINARIO_SOLO_B =
      UUID.fromString("30000000-0000-0000-0000-000000000003");
  private static final UUID VETERINARIO_INACTIVO =
      UUID.fromString("30000000-0000-0000-0000-000000000004");
  private static final UUID CLIENTE = UUID.fromString("40000000-0000-0000-0000-000000000001");
  private static final UUID ADMINISTRADOR = UUID.fromString("50000000-0000-0000-0000-000000000001");
  private static final UUID RECEPCION = UUID.fromString("60000000-0000-0000-0000-000000000001");

  private static final List<String> ROLES =
      List.of("clinica_admin", "recepcionista", "veterinario", "cliente", "super_admin");
  private static final Set<String> PERSONAL =
      Set.of("clinica_admin", "recepcionista", "veterinario");
  private static final Set<String> PERSONAL_Y_CLIENTE =
      Set.of("clinica_admin", "recepcionista", "veterinario", "cliente");
  private static final Set<String> ADMIN_Y_VETERINARIO = Set.of("clinica_admin", "veterinario");
  private static final Set<String> ADMIN = Set.of("clinica_admin");
  private static final Set<String> VET = Set.of("veterinario");
  private static final Set<String> CLI = Set.of("cliente");

  /** El lunes en que caen las citas de la prueba; el reloj está tres días antes. */
  private static final String DIA = "2027-01-04";

  /**
   * Una fila de la matriz.
   *
   * @param patron método y ruta tal como los declara el controlador
   * @param metodo método HTTP de la petición
   * @param ruta ruta concreta; {@code {vet}} se sustituye por el id del veterinario
   * @param cuerpo JSON de la petición, o {@code null}
   * @param permitidos roles que pasan la autorización
   */
  record Operacion(
      String patron, String metodo, String ruta, String cuerpo, Set<String> permitidos) {

    @Override
    public String toString() {
      return metodo + " " + ruta;
    }
  }

  private static String cita(String hora) {
    return """
        {"mascotaId":1,"veterinarioId":{vet},"tipo":"CONSULTORIO","consultorioId":1,\
        "inicio":"%sT%s:00Z","duracionMinutos":30}"""
        .formatted(DIA, hora);
  }

  private static final String HORARIO =
      """
      {"consultorioId":1,"esCierre":false,"activo":true,"diaSemana":2,\
      "horaInicio":"09:00","horaFin":"17:00"}""";

  private static final String HORARIO_VETERINARIO =
      """
      {"veterinarioId":{vet},"diaSemana":2,"horaInicio":"09:00","horaFin":"17:00"}""";

  private static final List<Operacion> MATRIZ =
      List.of(
          new Operacion(
              "POST /api/v1/citas", "POST", "/api/v1/citas", cita("11:00"), PERSONAL_Y_CLIENTE),
          new Operacion(
              "POST /api/v1/citas/solicitudes",
              "POST",
              "/api/v1/citas/solicitudes",
              cita("11:30"),
              PERSONAL_Y_CLIENTE),
          new Operacion(
              "POST /api/v1/citas/{id}/solicitud-cancelacion",
              "POST",
              "/api/v1/citas/1/solicitud-cancelacion",
              "{\"motivo\":\"No puedo asistir\"}",
              CLI),
          new Operacion(
              "POST /api/v1/citas/{id}/cancelacion/aprobar",
              "POST",
              "/api/v1/citas/1/cancelacion/aprobar",
              null,
              VET),
          new Operacion(
              "POST /api/v1/citas/{id}/cancelacion/rechazar",
              "POST",
              "/api/v1/citas/1/cancelacion/rechazar",
              "{\"motivo\":\"No corresponde\"}",
              VET),
          new Operacion(
              "POST /api/v1/citas/{id}/cancelar",
              "POST",
              "/api/v1/citas/1/cancelar",
              "{\"motivo\":\"La clínica cierra\"}",
              PERSONAL),
          new Operacion(
              "GET /api/v1/citas/solicitudes-cancelacion",
              "GET",
              "/api/v1/citas/solicitudes-cancelacion",
              null,
              VET),
          new Operacion(
              "POST /api/v1/citas/{id}/confirmar", "POST", "/api/v1/citas/1/confirmar", null, VET),
          new Operacion(
              "POST /api/v1/citas/{id}/atender", "POST", "/api/v1/citas/1/atender", null, VET),
          new Operacion(
              "POST /api/v1/citas/{id}/no-asistio",
              "POST",
              "/api/v1/citas/1/no-asistio",
              null,
              VET),
          new Operacion(
              "POST /api/v1/citas/{id}/reprogramar",
              "POST",
              "/api/v1/citas/1/reprogramar",
              cita("12:00"),
              PERSONAL),
          new Operacion(
              "GET /api/v1/bloqueos",
              "GET",
              "/api/v1/bloqueos?desde=" + DIA + "T00:00:00Z&hasta=2027-01-05T00:00:00Z",
              null,
              PERSONAL),
          new Operacion(
              "POST /api/v1/bloqueos",
              "POST",
              "/api/v1/bloqueos",
              """
              {"veterinarioId":{vet},"inicio":"%sT16:00:00Z","fin":"%sT16:30:00Z",\
              "motivo":"Curso"}"""
                  .formatted(DIA, DIA),
              ADMIN_Y_VETERINARIO),
          new Operacion(
              "DELETE /api/v1/bloqueos/{id}",
              "DELETE",
              "/api/v1/bloqueos/1",
              null,
              ADMIN_Y_VETERINARIO),
          new Operacion("GET /api/v1/consultorios", "GET", "/api/v1/consultorios", null, PERSONAL),
          new Operacion(
              "GET /api/v1/consultorios/{id}/citas-afectadas",
              "GET",
              "/api/v1/consultorios/1/citas-afectadas",
              null,
              ADMIN),
          new Operacion(
              "GET /api/v1/veterinarios/{id}/citas-afectadas",
              "GET",
              "/api/v1/veterinarios/1/citas-afectadas",
              null,
              ADMIN),
          new Operacion(
              "POST /api/v1/consultorios",
              "POST",
              "/api/v1/consultorios",
              "{\"nombre\":\"Norte\",\"activo\":true}",
              ADMIN),
          new Operacion(
              "PUT /api/v1/consultorios/{id}",
              "PUT",
              "/api/v1/consultorios/1",
              "{\"nombre\":\"Central\",\"activo\":true}",
              ADMIN),
          new Operacion(
              "GET /api/v1/horarios", "GET", "/api/v1/horarios?consultorioId=1", null, PERSONAL),
          new Operacion("POST /api/v1/horarios", "POST", "/api/v1/horarios", HORARIO, ADMIN),
          new Operacion("PUT /api/v1/horarios/{id}", "PUT", "/api/v1/horarios/1", HORARIO, ADMIN),
          new Operacion(
              "GET /api/v1/horarios-veterinario",
              "GET",
              "/api/v1/horarios-veterinario?veterinarioId={vet}",
              null,
              PERSONAL),
          new Operacion(
              "POST /api/v1/horarios-veterinario",
              "POST",
              "/api/v1/horarios-veterinario",
              HORARIO_VETERINARIO,
              ADMIN),
          new Operacion(
              "PUT /api/v1/horarios-veterinario/{id}",
              "PUT",
              "/api/v1/horarios-veterinario/1",
              HORARIO_VETERINARIO,
              ADMIN),
          new Operacion(
              "GET /api/v1/disponibilidad",
              "GET",
              "/api/v1/disponibilidad?fecha="
                  + DIA
                  + "&veterinarioId={vet}&consultorioId=1&duracionMinutos=30",
              null,
              PERSONAL),
          new Operacion("GET /api/v1/citas", "GET", "/api/v1/citas", null, PERSONAL),
          new Operacion("GET /api/v1/citas/{id}", "GET", "/api/v1/citas/1", null, PERSONAL),
          new Operacion("GET /api/v1/veterinarios", "GET", "/api/v1/veterinarios", null, PERSONAL));

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  @DynamicPropertySource
  static void conexion(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
  }

  private static long clinicaA;
  private static long clinicaB;
  private static String esquemaA;
  private static String esquemaB;
  private static long veterinarioId;
  private static long veterinarioSoloBId;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @MockitoBean Clock reloj;

  @Autowired
  @Qualifier("requestMappingHandlerMapping")
  RequestMappingHandlerMapping rutas;

  @BeforeAll
  static void migra() throws SQLException {
    ejecuta("CREATE SCHEMA catalogo");
    Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();
    clinicaA = Long.parseLong(valor(altaDeClinica("A")));
    esquemaA = valor("SELECT esquema FROM catalogo.clinica WHERE id = " + clinicaA);
    clinicaB = Long.parseLong(valor(altaDeClinica("B")));
    esquemaB = valor("SELECT esquema FROM catalogo.clinica WHERE id = " + clinicaB);
    for (String esquema : List.of(esquemaA, esquemaB)) {
      Flyway.configure()
          .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
          .schemas(esquema, "ext")
          .defaultSchema(esquema)
          .locations("filesystem:../database/migrations/tenant")
          .load()
          .migrate();
    }
  }

  private static String altaDeClinica(String nombre) {
    return "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES ('"
        + nombre
        + "', 'UTC') RETURNING id";
  }

  /**
   * La clínica A tiene una cita 1 pendiente del veterinario, pedida por el cliente vinculado, con
   * una solicitud de cancelación pendiente, y un bloqueo 1 del mismo veterinario. La clínica B
   * tiene dos citas, así que la cita 2 solo existe en B.
   */
  @BeforeEach
  void prepara() throws SQLException {
    Mockito.when(reloj.instant()).thenReturn(Instant.parse("2027-01-01T00:00:00Z"));
    Mockito.when(reloj.getZone()).thenReturn(ZoneOffset.UTC);
    for (String esquema : List.of(esquemaA, esquemaB)) {
      ejecuta(
          ("TRUNCATE %1$s.solicitud_cancelacion_cita, %1$s.cita, %1$s.bloqueo_agenda,"
                  + " %1$s.horario_veterinario, %1$s.horario_consultorio, %1$s.consultorio,"
                  + " %1$s.vinculacion_portal, %1$s.mascota, %1$s.propietario"
                  + " RESTART IDENTITY CASCADE")
              .formatted(esquema));
    }
    ejecuta("DELETE FROM catalogo.usuario_clinica");
    ejecuta("UPDATE catalogo.clinica SET zona_horaria='America/Mexico_City' WHERE id=" + clinicaA);
    veterinarioId =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
                    + VETERINARIO
                    + "', "
                    + clinicaA
                    + ", 'veterinario') RETURNING id"));
    long otroEnB =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
                    + VETERINARIO
                    + "', "
                    + clinicaB
                    + ", 'veterinario') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
            + OTRO_VETERINARIO
            + "', "
            + clinicaA
            + ", 'veterinario'), ('"
            + CLIENTE
            + "', "
            + clinicaA
            + ", 'cliente'), ('"
            + ADMINISTRADOR
            + "', "
            + clinicaA
            + ", 'clinica_admin'), ('"
            + RECEPCION
            + "', "
            + clinicaA
            + ", 'recepcionista'), ('"
            + VETERINARIO_INACTIVO
            + "', "
            + clinicaA
            + ", 'veterinario')");
    ejecuta(
        "UPDATE catalogo.usuario_clinica SET estado='INACTIVO' WHERE keycloak_id='"
            + VETERINARIO_INACTIVO
            + "'");
    veterinarioSoloBId =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('"
                    + VETERINARIO_SOLO_B
                    + "', "
                    + clinicaB
                    + ", 'veterinario') RETURNING id"));
    long plan =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Agenda "
                    + System.nanoTime()
                    + "') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES ("
            + plan
            + ", 'portal_cliente')");
    ejecuta("UPDATE catalogo.clinica SET plan_id = " + plan);

    datosDeAgenda(esquemaA, veterinarioId, 1);
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".vinculacion_portal (propietario_id, keycloak_id) VALUES (1, '"
            + CLIENTE
            + "')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".solicitud_cancelacion_cita (cita_id, cliente_keycloak_id, motivo) VALUES (1, '"
            + CLIENTE
            + "', 'Viaje')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".bloqueo_agenda (veterinario_id, inicio, fin, motivo) VALUES ("
            + veterinarioId
            + ", '"
            + DIA
            + "T15:00:00Z', '"
            + DIA
            + "T15:30:00Z', 'Curso')");
    datosDeAgenda(esquemaB, otroEnB, 2);
  }

  /** Propietario, mascota, consultorio con horario de lunes y tantas citas como se pidan. */
  private static void datosDeAgenda(String esquema, long veterinario, int citas)
      throws SQLException {
    ejecuta(
        ("INSERT INTO %1$s.propietario (nombre, telefono) VALUES ('Ana', '5511111111');"
                + " INSERT INTO %1$s.mascota (propietario_id, nombre, especie)"
                + " VALUES (1, 'Luna', 'GATO');"
                + " INSERT INTO %1$s.consultorio (nombre) VALUES ('Central');"
                + " INSERT INTO %1$s.horario_consultorio (consultorio_id, dia_semana, inicio, fin)"
                + " VALUES (1, 1, '09:00', '17:00')")
            .formatted(esquema));
    ejecuta(
        ("INSERT INTO %1$s.horario_veterinario (veterinario_id, dia_semana, inicio, fin)"
                + " SELECT %2$d, d, '00:00', '23:59' FROM generate_series(1, 7) d")
            .formatted(esquema, veterinario));
    for (int i = 0; i < citas; i++) {
      String hora = "%02d".formatted(9 + i);
      ejecuta(
          ("INSERT INTO %1$s.cita (mascota_id, veterinario_id, tipo, consultorio_id, inicio, fin,"
                  + " estado, origen, cliente_keycloak_id) VALUES (1, %2$d, 'CONSULTORIO', 1,"
                  + " '%3$sT%4$s:00:00Z', '%3$sT%4$s:30:00Z', 'PENDIENTE', 'CLIENTE', '%5$s')")
              .formatted(esquema, veterinario, DIA, hora, CLIENTE));
    }
  }

  static Stream<Arguments> operacionesPorRol() {
    List<Arguments> casos = new ArrayList<>();
    for (Operacion operacion : MATRIZ) {
      for (String rol : ROLES) {
        casos.add(Arguments.of(operacion, rol));
      }
    }
    return casos.stream();
  }

  static Stream<Operacion> operaciones() {
    return MATRIZ.stream();
  }

  @ParameterizedTest(name = "{1} → {0}")
  @MethodSource("operacionesPorRol")
  void cada_rol_recibe_lo_que_dice_la_matriz(Operacion operacion, String rol) throws Exception {
    String antes = foto();
    UUID usuario = usuarioDe(rol);

    ResultActions respuesta =
        mockMvc.perform(conToken(peticion(operacion), usuario, clinicaA, rol));

    int codigo = respuesta.andReturn().getResponse().getStatus();
    if (operacion.permitidos().contains(rol)) {
      assertThat(codigo)
          .as("%s debe pasar la autorización de %s", rol, operacion)
          .isNotIn(401, 403);
    } else {
      respuesta
          .andExpect(status().isForbidden())
          .andExpect(jsonPath("$.success").value(false))
          .andExpect(jsonPath("$.data").doesNotExist());
      assertThat(foto()).as("un 403 no cambia nada").isEqualTo(antes);
    }
  }

  @ParameterizedTest(name = "sin token → {0}")
  @MethodSource("operaciones")
  void sin_token_responde_401_con_el_sobre_y_no_cambia_nada(Operacion operacion) throws Exception {
    String antes = foto();

    mockMvc
        .perform(peticion(operacion))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").doesNotExist());

    assertThat(foto()).isEqualTo(antes);
  }

  /**
   * La cita 2 solo existe en la clínica B: con el token de A no existe, aunque el id sea válido.
   */
  @Test
  void una_cita_de_otra_clinica_es_no_encontrada_y_no_cambia() throws Exception {
    String antesB = valor("SELECT string_agg(estado, ',' ORDER BY id) FROM " + esquemaB + ".cita");

    for (String accion : List.of("confirmar", "atender", "no-asistio")) {
      mockMvc
          .perform(
              conToken(post("/api/v1/citas/2/" + accion), VETERINARIO, clinicaA, "veterinario"))
          .andExpect(status().isNotFound())
          .andExpect(jsonPath("$.success").value(false));
    }

    assertThat(valor("SELECT string_agg(estado, ',' ORDER BY id) FROM " + esquemaB + ".cita"))
        .isEqualTo(antesB);
  }

  @Test
  void agenda_incluye_datos_relacionados_y_solo_citas_de_la_clinica_activa() throws Exception {
    String rango = "?desde=2027-01-04T00:00:00&hasta=2027-01-05T00:00:00";
    getComoVeterinario("/api/v1/citas" + rango, clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data[0].propietarioNombre").value("Ana"))
        .andExpect(jsonPath("$.data[0].veterinarioKeycloakId").value(VETERINARIO.toString()))
        .andExpect(jsonPath("$.data[0].consultorioNombre").value("Central"))
        .andExpect(jsonPath("$.data[0].estado").value("PENDIENTE"));

    getComoVeterinario("/api/v1/citas" + rango, clinicaB)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2));
  }

  @Test
  void veterinarios_son_solo_los_activos_de_la_clinica_del_token() throws Exception {
    getComoVeterinario("/api/v1/veterinarios", clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(
            jsonPath("$.data[*].keycloakId")
                .value(containsInAnyOrder(VETERINARIO.toString(), OTRO_VETERINARIO.toString())));

    getComoVeterinario("/api/v1/veterinarios", clinicaB)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(
            jsonPath("$.data[*].keycloakId")
                .value(containsInAnyOrder(VETERINARIO.toString(), VETERINARIO_SOLO_B.toString())));
  }

  @Test
  void agenda_usa_zona_local_filtros_y_valida_el_rango() throws Exception {
    String base = "/api/v1/citas?desde=2027-01-04T00:00:00&hasta=2027-01-04T04:00:00";
    getComoVeterinario(base + "&veterinarioId=" + veterinarioId + "&consultorioId=1", clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));

    getComoVeterinario(base + "&veterinarioId=" + veterinarioSoloBId, clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data").isEmpty());

    getComoVeterinario(base + "&consultorioId=999", clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data").isEmpty());

    getComoVeterinario(
            "/api/v1/citas?desde=2027-01-05T00:00:00&hasta=2027-01-04T00:00:00", clinicaA)
        .andExpect(status().isUnprocessableEntity());

    getComoVeterinario("/api/v1/citas?desde=2027-01-04T00:00:00", clinicaA)
        .andExpect(status().isUnprocessableEntity());
  }

  @Test
  void agenda_sin_rango_usa_la_semana_actual_de_la_zona_de_la_clinica() throws Exception {
    Mockito.when(reloj.instant()).thenReturn(Instant.parse("2027-01-05T05:30:00Z"));

    getComoVeterinario("/api/v1/citas", clinicaA)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));
  }

  /** Falla si se quita el filtro por veterinario: otro veterinario no toca la cita ajena. */
  @Test
  void otro_veterinario_no_confirma_ni_resuelve_la_cita_ajena() throws Exception {
    for (String ruta :
        List.of(
            "/api/v1/citas/1/confirmar",
            "/api/v1/citas/1/no-asistio",
            "/api/v1/citas/1/cancelacion/aprobar")) {
      mockMvc
          .perform(conToken(post(ruta), OTRO_VETERINARIO, clinicaA, "veterinario"))
          .andExpect(status().isForbidden());
    }

    assertThat(valor("SELECT estado FROM " + esquemaA + ".cita WHERE id = 1"))
        .isEqualTo("PENDIENTE");
    assertThat(valor("SELECT estado FROM " + esquemaA + ".solicitud_cancelacion_cita"))
        .isEqualTo("PENDIENTE");
  }

  /** Un endpoint nuevo de la agenda sin fila en la matriz no pasa sin que alguien lo decida. */
  @Test
  void todo_endpoint_de_la_agenda_esta_en_la_matriz() {
    Set<String> declarados = new TreeSet<>();
    rutas
        .getHandlerMethods()
        .forEach(
            (info, metodo) -> {
              if (metodo.getBeanType().getPackageName().startsWith("com.vetcat.citas")) {
                for (var verbo : info.getMethodsCondition().getMethods()) {
                  for (String ruta : info.getPatternValues()) {
                    declarados.add(verbo.name() + " " + ruta);
                  }
                }
              }
            });
    Set<String> enLaMatriz = new TreeSet<>();
    MATRIZ.forEach(operacion -> enLaMatriz.add(operacion.patron()));

    assertThat(declarados).isNotEmpty().isEqualTo(enLaMatriz);
  }

  /** Cada rol entra con una persona que tiene esa membresía activa en la clínica A. */
  private static UUID usuarioDe(String rol) {
    return switch (rol) {
      case "clinica_admin" -> ADMINISTRADOR;
      case "recepcionista" -> RECEPCION;
      case "cliente" -> CLIENTE;
      default -> VETERINARIO;
    };
  }

  private static MockHttpServletRequestBuilder peticion(Operacion operacion) {
    String ruta = operacion.ruta().replace("{vet}", Long.toString(veterinarioId));
    MockHttpServletRequestBuilder peticion =
        switch (operacion.metodo()) {
          case "GET" -> get(ruta);
          case "POST" -> post(ruta);
          case "PUT" -> put(ruta);
          case "DELETE" -> delete(ruta);
          default -> throw new IllegalArgumentException(operacion.metodo());
        };
    if (operacion.cuerpo() == null) {
      return peticion;
    }
    return peticion
        .contentType(MediaType.APPLICATION_JSON)
        .content(operacion.cuerpo().replace("{vet}", Long.toString(veterinarioId)));
  }

  private MockHttpServletRequestBuilder conToken(
      MockHttpServletRequestBuilder peticion, UUID usuario, long clinica, String rol) {
    return peticion.header(
        "Authorization", "Bearer " + tokens.emitir(usuario.toString(), clinica, List.of(rol)));
  }

  private ResultActions getComoVeterinario(String ruta, long clinica) throws Exception {
    return mockMvc.perform(conToken(get(ruta), VETERINARIO, clinica, "veterinario"));
  }

  /** Todo lo que una petición de la agenda podría cambiar en la clínica A. */
  private static String foto() throws SQLException {
    return valor(
        ("SELECT concat_ws(' / ',"
                + " (SELECT string_agg(id || estado || inicio, '|' ORDER BY id) FROM %1$s.cita),"
                + " (SELECT string_agg(id || estado, '|' ORDER BY id)"
                + "    FROM %1$s.solicitud_cancelacion_cita),"
                + " (SELECT string_agg(id || activo::text, '|' ORDER BY id) FROM %1$s.bloqueo_agenda),"
                + " (SELECT string_agg(id || nombre || activo::text, '|' ORDER BY id)"
                + "    FROM %1$s.consultorio),"
                + " (SELECT count(*)::text FROM %1$s.horario_consultorio))")
            .formatted(esquemaA));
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

  private static String valor(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }
}
