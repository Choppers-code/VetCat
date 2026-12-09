package com.vetcat.vacunas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.vetcat.plataforma.repository.MigracionTenantRepository;
import com.vetcat.plataforma.service.MigradorTenant;
import com.vetcat.security.TokenTenantService;
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Contrato HTTP, permisos y aislamiento del catálogo de vacunas. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class VacunasCatalogoHttpTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static HikariDataSource pool;
  private static long clinicaA;
  private static long clinicaB;
  private static String esquemaA;
  private static String esquemaB;

  private record ClinicaPrueba(long id, String esquema) {}

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;

  @DynamicPropertySource
  static void conexion(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
  }

  @BeforeAll
  static void migraCatalogoYDosTenants() throws SQLException {
    try (Connection conexion = conexion();
        Statement sentencia = conexion.createStatement()) {
      sentencia.execute("CREATE SCHEMA catalogo");
    }
    Flyway.configure()
        .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
        .schemas("catalogo")
        .defaultSchema("catalogo")
        .locations("filesystem:../database/migrations/catalogo")
        .load()
        .migrate();

    HikariConfig config = new HikariConfig();
    config.setJdbcUrl(POSTGRES.getJdbcUrl());
    config.setUsername(POSTGRES.getUsername());
    config.setPassword(POSTGRES.getPassword());
    pool = new HikariDataSource(config);

    MigracionTenantRepository estados = new MigracionTenantRepository(pool);
    MigradorTenant migrador =
        new MigradorTenant(pool, estados, "filesystem:../database/migrations/tenant");
    ClinicaPrueba clinica = registraClinica(estados, migrador, "Catálogo A");
    clinicaA = clinica.id();
    esquemaA = clinica.esquema();
    clinica = registraClinica(estados, migrador, "Catálogo B");
    clinicaB = clinica.id();
    esquemaB = clinica.esquema();
  }

  @AfterAll
  static void cierraPool() {
    if (pool != null) {
      pool.close();
    }
  }

  @BeforeEach
  void limpiaCatalogos() throws SQLException {
    for (String esquema : List.of(esquemaA, esquemaB)) {
      ejecuta(
          "TRUNCATE "
              + esquema
              + ".vacuna_aplicada_version, "
              + esquema
              + ".vacuna_aplicada, "
              + esquema
              + ".vacuna_catalogo RESTART IDENTITY");
    }
    ejecuta(
        "UPDATE catalogo.clinica SET plan_id = NULL WHERE id IN ("
            + clinicaA
            + ", "
            + clinicaB
            + ")");
  }

  @Test
  void consultar_catalogo_solo_muestra_vacunas_activas() throws Exception {
    long activa = crearVacuna(clinicaA, "Rabia", "PERRO", 365, "clinica_admin");
    crearVacuna(clinicaA, "Triple felina", "GATO", 180, "veterinario");
    editar(
            clinicaA,
            activa,
            "{\"nombre\":\"Rabia\",\"especie\":\"PERRO\","
                + "\"intervaloDias\":365,\"activo\":false}",
            "clinica_admin")
        .andExpect(status().isOk());

    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("veterinario", clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].nombre").value("Triple felina"))
        .andExpect(jsonPath("$.data[0].especie").value("GATO"))
        .andExpect(jsonPath("$.data[0].intervaloDias").value(180));

    assertThat(
            texto("SELECT activo::text FROM " + esquemaA + ".vacuna_catalogo WHERE id = " + activa))
        .isEqualTo("false");
  }

  @Test
  void el_administrador_lista_tambien_las_inactivas_y_los_demas_roles_no() throws Exception {
    long activa = crearVacuna(clinicaA, "Rabia", "PERRO", 365, "clinica_admin");
    long baja = crearVacuna(clinicaA, "Triple felina", "GATO", 180, "clinica_admin");
    editar(
            clinicaA,
            baja,
            "{\"nombre\":\"Triple felina\",\"especie\":\"GATO\","
                + "\"intervaloDias\":180,\"activo\":false}",
            "clinica_admin")
        .andExpect(status().isOk());

    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA)))
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value((int) activa));
    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .param("incluirInactivos", "true")
                .header("Authorization", bearer("clinica_admin", clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[?(@.id == " + baja + ")].activo").value(false));

    // La otra clínica no ve las de esta, ni siquiera con el parámetro.
    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .param("incluirInactivos", "true")
                .header("Authorization", bearer("clinica_admin", clinicaB)))
        .andExpect(jsonPath("$.data.length()").value(0));
    for (String rol : List.of("veterinario", "recepcionista")) {
      mockMvc
          .perform(
              get("/api/v1/vacunas/catalogo")
                  .param("incluirInactivos", "true")
                  .header("Authorization", bearer(rol, clinicaA)))
          .andExpect(status().isForbidden());
    }
  }

  @Test
  void rechaza_un_nombre_repetido_para_la_misma_especie_con_409() throws Exception {
    long rabia = crearVacuna(clinicaA, "Triple felina", "GATO", 180, "clinica_admin");
    String repetida =
        "{\"nombre\":\"  triple   FELINA \",\"especie\":\"GATO\",\"intervaloDias\":90}";

    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(repetida))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(
            jsonPath("$.message").value("Ya existe una vacuna con ese nombre para esa especie"));

    // Otra especie, u otra clínica, sí puede usar el nombre.
    crearVacuna(clinicaA, "Triple felina", "PERRO", 90, "clinica_admin");
    crearVacuna(clinicaB, "Triple felina", "GATO", 90, "clinica_admin");

    // Una dada de baja sigue ocupando el nombre.
    editar(
            clinicaA,
            rabia,
            "{\"nombre\":\"Triple felina\",\"especie\":\"GATO\","
                + "\"intervaloDias\":180,\"activo\":false}",
            "clinica_admin")
        .andExpect(status().isOk());
    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("veterinario", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(repetida))
        .andExpect(status().isConflict());
  }

  @Test
  void renombrar_a_un_nombre_existente_da_409_pero_guardar_sin_cambiar_el_nombre_no()
      throws Exception {
    long rabia = crearVacuna(clinicaA, "Rabia", "PERRO", 365, "clinica_admin");
    crearVacuna(clinicaA, "Moquillo", "PERRO", 365, "clinica_admin");

    editar(
            clinicaA,
            rabia,
            "{\"nombre\":\"moquillo\",\"especie\":\"PERRO\",\"intervaloDias\":365}",
            "clinica_admin")
        .andExpect(status().isConflict());
    editar(
            clinicaA,
            rabia,
            "{\"nombre\":\"RABIA\",\"especie\":\"PERRO\",\"intervaloDias\":180}",
            "clinica_admin")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.intervaloDias").value(180));
  }

  @Test
  void mantiene_vacunas_y_valida_nombre_especie_e_intervalo() throws Exception {
    MvcResult alta =
        mockMvc
            .perform(
                post("/api/v1/vacunas/catalogo")
                    .header("Authorization", bearer("clinica_admin", clinicaA))
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"nombre\":\"  Rabia  \",\"especie\":\"PERRO\","
                            + "\"intervaloDias\":365}"))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.data.nombre").value("Rabia"))
            .andExpect(jsonPath("$.data.especie").value("PERRO"))
            .andExpect(jsonPath("$.data.intervaloDias").value(365))
            .andReturn();
    long vacunaId =
        ((Number) JsonPath.read(alta.getResponse().getContentAsString(), "$.data.id")).longValue();
    long propietarioId =
        numero(
            "INSERT INTO "
                + esquemaA
                + ".propietario (nombre, telefono) VALUES ('Propietario', '"
                + System.nanoTime()
                + "') RETURNING id");
    long mascotaId =
        numero(
            "INSERT INTO "
                + esquemaA
                + ".mascota (propietario_id, nombre, especie) VALUES ("
                + propietarioId
                + ", 'Luna', 'PERRO') RETURNING id");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".vacuna_aplicada (mascota_id, vacuna_id, fecha_aplicacion,"
            + " proxima_dosis_calculada, proxima_dosis, intervalo_dias, veterinario_id)"
            + " VALUES ("
            + mascotaId
            + ", "
            + vacunaId
            + ", DATE '2026-01-01', DATE '2027-01-01', DATE '2027-01-01', 365, 1)");

    editar(
            clinicaA,
            vacunaId,
            "{\"nombre\":\"Rabia canina\",\"especie\":\"PERRO\"," + "\"intervaloDias\":400}",
            "veterinario")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.nombre").value("Rabia canina"))
        .andExpect(jsonPath("$.data.intervaloDias").value(400));
    assertThat(
            texto(
                "SELECT proxima_dosis::text FROM "
                    + esquemaA
                    + ".vacuna_aplicada WHERE vacuna_id = "
                    + vacunaId))
        .isEqualTo("2027-01-01");

    editar(
            clinicaA,
            vacunaId,
            "{\"nombre\":\"Rabia canina\",\"especie\":\"PERRO\","
                + "\"intervaloDias\":400,\"activo\":false}",
            "clinica_admin")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.activo").value(false));
    assertThat(
            texto(
                "SELECT activo::text FROM " + esquemaA + ".vacuna_catalogo WHERE id = " + vacunaId))
        .isEqualTo("false");
    assertThat(
            texto(
                "SELECT proxima_dosis::text FROM "
                    + esquemaA
                    + ".vacuna_aplicada WHERE vacuna_id = "
                    + vacunaId))
        .isEqualTo("2027-01-01");

    for (String cuerpo :
        List.of(
            "{\"nombre\":\"  \",\"especie\":\"PERRO\",\"intervaloDias\":365}",
            "{\"nombre\":\"" + "x".repeat(121) + "\",\"especie\":\"PERRO\",\"intervaloDias\":365}",
            "{\"nombre\":\"Rabia\",\"especie\":\"DRAGON\",\"intervaloDias\":365}",
            "{\"nombre\":\"Rabia\",\"especie\":\"PERRO\",\"intervaloDias\":0}")) {
      mockMvc
          .perform(
              post("/api/v1/vacunas/catalogo")
                  .header("Authorization", bearer("clinica_admin", clinicaA))
                  .contentType(MediaType.APPLICATION_JSON)
                  .content(cuerpo))
          .andExpect(status().isUnprocessableEntity())
          .andExpect(jsonPath("$.success").value(false));
    }
  }

  @Test
  void permisos_y_autenticacion_siguen_la_matriz_de_vacunas() throws Exception {
    crearVacuna(clinicaA, "Rabia para recepción", "PERRO", 365, "clinica_admin");
    mockMvc
        .perform(get("/api/v1/vacunas/catalogo"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.success").value(false));
    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"nombre\":\"Sin sesión\",\"especie\":\"PERRO\",\"intervaloDias\":365}"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.success").value(false));

    for (String rol : List.of("clinica_admin", "veterinario", "recepcionista")) {
      var respuesta =
          mockMvc
              .perform(
                  get("/api/v1/vacunas/catalogo").header("Authorization", bearer(rol, clinicaA)))
              .andExpect(status().isOk());
      if (rol.equals("recepcionista")) {
        respuesta
            .andExpect(jsonPath("$.data[0].nombre").value("Rabia para recepción"))
            .andExpect(jsonPath("$.data[0].especie").value("PERRO"))
            .andExpect(jsonPath("$.data[0].intervaloDias").doesNotExist())
            .andExpect(jsonPath("$.data[0].conceptoId").doesNotExist());
      }
    }
    for (String rol : List.of("cliente", "super_admin")) {
      mockMvc
          .perform(get("/api/v1/vacunas/catalogo").header("Authorization", bearer(rol, clinicaA)))
          .andExpect(status().isForbidden())
          .andExpect(jsonPath("$.success").value(false));
    }

    String cuerpo = "{\"nombre\":\"Influenza\",\"especie\":\"PERRO\",\"intervaloDias\":365}";
    for (String rol : List.of("clinica_admin", "veterinario")) {
      // Un nombre por rol: el catálogo no admite repetidos (#602).
      mockMvc
          .perform(
              post("/api/v1/vacunas/catalogo")
                  .header("Authorization", bearer(rol, clinicaA))
                  .contentType(MediaType.APPLICATION_JSON)
                  .content(cuerpo.replace("Influenza", "Influenza " + rol)))
          .andExpect(status().isCreated());
    }
    for (String rol : List.of("recepcionista", "cliente", "super_admin")) {
      mockMvc
          .perform(
              post("/api/v1/vacunas/catalogo")
                  .header("Authorization", bearer(rol, clinicaA))
                  .contentType(MediaType.APPLICATION_JSON)
                  .content(cuerpo))
          .andExpect(status().isForbidden())
          .andExpect(jsonPath("$.success").value(false));
    }
    long id = crearVacuna(clinicaA, "Vacuna para editar", "GATO", 180, "clinica_admin");
    for (String rol : List.of("recepcionista", "cliente", "super_admin")) {
      editar(
              clinicaA,
              id,
              "{\"nombre\":\"No autorizada\",\"especie\":\"GATO\",\"intervaloDias\":180}",
              rol)
          .andExpect(status().isForbidden())
          .andExpect(jsonPath("$.success").value(false));
    }
  }

  @Test
  void asociar_concepto_exige_ventas_y_que_exista_en_el_tenant() throws Exception {
    long conceptoDeA =
        numero(
            "INSERT INTO "
                + esquemaA
                + ".concepto (nombre, tipo, precio) VALUES ('Vacuna A "
                + UUID.randomUUID()
                + "', 'PRODUCTO', 10) RETURNING id");
    long conceptoDeB =
        numero(
            "INSERT INTO "
                + esquemaB
                + ".concepto (nombre, tipo, precio) VALUES ('Vacuna B "
                + UUID.randomUUID()
                + "', 'PRODUCTO', 10) RETURNING id");

    while (existeConceptoEnA(conceptoDeB)) {
      conceptoDeB =
          numero(
              "INSERT INTO "
                  + esquemaB
                  + ".concepto (nombre, tipo, precio) VALUES ('Vacuna B "
                  + UUID.randomUUID()
                  + "', 'PRODUCTO', 10) RETURNING id");
    }

    String solicitudConConcepto =
        "{\"nombre\":\"Vacuna ligada\",\"especie\":\"PERRO\","
            + "\"intervaloDias\":365,\"conceptoId\":";
    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(solicitudConConcepto + conceptoDeA + "}"))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.success").value(false));

    asignaPlan(clinicaA, "ventas");

    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"Vacuna cruzada\",\"especie\":\"PERRO\","
                        + "\"intervaloDias\":365,\"conceptoId\":"
                        + conceptoDeB
                        + "}"))
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.success").value(false));

    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(solicitudConConcepto + conceptoDeA + "}"))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.conceptoId").value(conceptoDeA));

    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("recepcionista", clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[0].existencia").doesNotExist());

    asignaPlan(clinicaA, "ventas", "inventario");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".inventario_producto (concepto_id, unidad) VALUES ("
            + conceptoDeA
            + ", 'dosis')");
    ejecuta(
        "INSERT INTO "
            + esquemaA
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES ("
            + conceptoDeA
            + ", 4, 4, '"
            + UUID.randomUUID()
            + "')");
    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("recepcionista", clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[0].existencia").value(4))
        .andExpect(jsonPath("$.data[0].intervaloDias").doesNotExist());

    mockMvc
        .perform(
            post("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("veterinario", clinicaA))
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"nombre\":\"Asociación veterinario\",\"especie\":\"PERRO\","
                        + "\"intervaloDias\":365,\"conceptoId\":"
                        + conceptoDeA
                        + "}"))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void dos_clinicas_no_pueden_consultar_ni_editar_el_catalogo_ajeno() throws Exception {
    long vacunaDeB = crearVacuna(clinicaB, "Rabia B", "PERRO", 365, "clinica_admin");

    mockMvc
        .perform(
            get("/api/v1/vacunas/catalogo")
                .header("Authorization", bearer("clinica_admin", clinicaA)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data").isEmpty());

    editar(
            clinicaA,
            vacunaDeB,
            "{\"nombre\":\"Modificada desde A\",\"especie\":\"PERRO\"," + "\"intervaloDias\":365}",
            "clinica_admin")
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.success").value(false));
    assertThat(texto("SELECT nombre FROM " + esquemaB + ".vacuna_catalogo WHERE id = " + vacunaDeB))
        .isEqualTo("Rabia B");
  }

  private long crearVacuna(long clinicaId, String nombre, String especie, int intervalo, String rol)
      throws Exception {
    MvcResult respuesta =
        mockMvc
            .perform(
                post("/api/v1/vacunas/catalogo")
                    .header("Authorization", bearer(rol, clinicaId))
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(
                        "{\"nombre\":\""
                            + nombre
                            + "\",\"especie\":\""
                            + especie
                            + "\",\"intervaloDias\":"
                            + intervalo
                            + "}"))
            .andExpect(status().isCreated())
            .andReturn();
    return ((Number) JsonPath.read(respuesta.getResponse().getContentAsString(), "$.data.id"))
        .longValue();
  }

  private org.springframework.test.web.servlet.ResultActions editar(
      long clinicaId, long id, String cuerpo, String rol) throws Exception {
    return mockMvc.perform(
        put("/api/v1/vacunas/catalogo/" + id)
            .header("Authorization", bearer(rol, clinicaId))
            .contentType(MediaType.APPLICATION_JSON)
            .content(cuerpo));
  }

  private String bearer(String rol, long clinicaId) {
    return "Bearer " + tokens.emitir(UUID.randomUUID().toString(), clinicaId, List.of(rol));
  }

  private static ClinicaPrueba registraClinica(
      MigracionTenantRepository estados, MigradorTenant migrador, String nombre)
      throws SQLException {
    long id;
    String esquema;
    try (Connection conexion = conexion();
        PreparedStatement sentencia =
            conexion.prepareStatement(
                "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES (?, 'UTC')"
                    + " RETURNING id, esquema")) {
      sentencia.setString(1, nombre);
      try (ResultSet resultado = sentencia.executeQuery()) {
        resultado.next();
        id = resultado.getLong("id");
        esquema = resultado.getString("esquema");
      }
    }
    estados.registrarPendiente(esquema);
    migrador.aplicar(esquema);
    return new ClinicaPrueba(id, esquema);
  }

  private static boolean existeConceptoEnA(long conceptoId) throws SQLException {
    try (Connection conexion = conexion();
        PreparedStatement sentencia =
            conexion.prepareStatement(
                "SELECT EXISTS (SELECT 1 FROM " + esquemaA + ".concepto WHERE id = ?)")) {
      sentencia.setLong(1, conceptoId);
      try (ResultSet resultado = sentencia.executeQuery()) {
        resultado.next();
        return resultado.getBoolean(1);
      }
    }
  }

  private static void asignaPlan(long clinicaId, String... funciones) throws SQLException {
    long plan =
        numero(
            "INSERT INTO catalogo.plan (nombre) VALUES ('Vacunas "
                + UUID.randomUUID()
                + "') RETURNING id");
    for (String funcion : funciones) {
      ejecuta(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES ("
              + plan
              + ", '"
              + funcion
              + "')");
    }
    ejecuta("UPDATE catalogo.clinica SET plan_id = " + plan + " WHERE id = " + clinicaId);
  }

  private static Connection conexion() throws SQLException {
    return DriverManager.getConnection(
        POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword());
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection conexion = conexion();
        Statement sentencia = conexion.createStatement()) {
      sentencia.execute(sql);
    }
  }

  private static long numero(String sql) throws SQLException {
    return Long.parseLong(texto(sql));
  }

  private static String texto(String sql) throws SQLException {
    try (Connection conexion = conexion();
        Statement sentencia = conexion.createStatement();
        ResultSet resultado = sentencia.executeQuery(sql)) {
      resultado.next();
      return resultado.getString(1);
    }
  }
}
