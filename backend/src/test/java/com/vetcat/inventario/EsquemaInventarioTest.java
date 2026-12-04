package com.vetcat.inventario;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.inventario.dto.InventarioDtos.ProductoRequest;
import com.vetcat.inventario.repository.InventarioRepository;
import com.vetcat.inventario.service.ConceptoInventario;
import com.vetcat.inventario.service.InventarioException;
import com.vetcat.inventario.service.InventarioService;
import com.vetcat.security.TokenTenantService;
import com.vetcat.tenancy.TenantContext;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicLong;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Restricciones e aislamiento del esquema tenant de inventario. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class EsquemaInventarioTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final String CLINICA_A = "clinica_001";
  private static final String CLINICA_B = "clinica_002";
  private static final long SIN_INVENTARIO = 3;
  private static final UUID AUTOR = UUID.randomUUID();
  private static final AtomicLong IDS = new AtomicLong(910000);

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
  }

  @BeforeAll
  static void migraDosClinicas() throws SQLException {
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
    long plan =
        Long.parseLong(
            consulta(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Plan inventario test') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES ("
            + plan
            + ", 'inventario'), ("
            + plan
            + ", 'ventas')");
    ejecuta(
        """
        INSERT INTO catalogo.clinica (id, nombre, zona_horaria, plan_id)
        OVERRIDING SYSTEM VALUE
        VALUES (1, 'Inventario A', 'America/Mexico_City', %1$d),
               (2, 'Inventario B', 'America/Mexico_City', %1$d),
               (3, 'Sin inventario', 'America/Mexico_City', NULL)
        """
            .formatted(plan));
    for (String esquema : new String[] {CLINICA_A, CLINICA_B}) {
      Flyway.configure()
          .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
          .schemas(esquema, "ext")
          .defaultSchema(esquema)
          .locations("filesystem:../database/migrations/tenant")
          .load()
          .migrate();
    }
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

  private static String consulta(String sql) throws SQLException {
    try (Connection c = conexion();
        Statement s = c.createStatement();
        var rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }

  private static void producto(String esquema, long id, String unidad) throws SQLException {
    ejecuta(
        "INSERT INTO "
            + esquema
            + ".inventario_producto (concepto_id, unidad) VALUES ("
            + id
            + ", '"
            + unidad
            + "')");
  }

  @Test
  void restante_no_puede_ser_negativo_y_los_movimientos_son_inmutables() throws SQLException {
    producto(CLINICA_A, 1, "pieza");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (1, 2, 1, gen_random_uuid())");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + CLINICA_A + ".entrada_inventario SET restante = -1 WHERE id = 1"))
        .hasMessageContaining("entrada_inventario_restante_valido");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)"
            + " VALUES (1, 'AJUSTE', 1, 1, gen_random_uuid(), 'inventario inicial')");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id)"
                        + " VALUES (1, 'AJUSTE', -1, 0, gen_random_uuid())"))
        .hasMessageContaining("movimiento_inventario_ajuste_con_motivo");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE " + CLINICA_A + ".movimiento_inventario SET saldo = 2 WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(
            () -> ejecuta("DELETE FROM " + CLINICA_A + ".movimiento_inventario WHERE id = 1"))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(() -> ejecuta("TRUNCATE " + CLINICA_A + ".movimiento_inventario"))
        .hasMessageContaining("inmutable");
  }

  @Test
  void dos_esquemas_de_clinica_no_comparten_productos_ni_entradas() throws SQLException {
    producto(CLINICA_A, 22, "caja");
    producto(CLINICA_B, 22, "frasco");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (22, 3, 3, gen_random_uuid())");

    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_A + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("caja");
    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_B + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("frasco");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_A + ".entrada_inventario"))
        .isEqualTo("1");
    assertThat(consulta("SELECT count(*) FROM " + CLINICA_B + ".entrada_inventario"))
        .isEqualTo("0");
    ejecuta(
        "UPDATE "
            + CLINICA_A
            + ".inventario_producto SET unidad = 'paquete' WHERE concepto_id = 22");
    assertThat(
            consulta(
                "SELECT unidad FROM " + CLINICA_B + ".inventario_producto WHERE concepto_id = 22"))
        .isEqualTo("frasco");
  }

  @Test
  void http_aisla_productos_y_entradas_entre_clinicas() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "caja", false).andExpect(status().isOk());
    entrada(1, "clinica_admin", id, "{\"cantidad\":3}").andExpect(status().isCreated());

    como(1, "clinica_admin", get("/api/v1/inventario/productos"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")].unidad").value(contains("caja")))
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")].existencia").value(contains(3)));
    long otroId = IDS.incrementAndGet();
    configura(2, otroId, "frasco", false).andExpect(status().isOk());
    como(2, "clinica_admin", get("/api/v1/inventario/productos"))
        .andExpect(status().isOk())
        .andExpect(
            jsonPath("$.data[?(@.productoId == " + otroId + ")].unidad").value(contains("frasco")))
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")]").value(empty()));
  }

  @Test
  void http_aplica_autorizacion_plan_y_tipo_del_concepto() throws Exception {
    mockMvc.perform(get("/api/v1/inventario/productos")).andExpect(status().isUnauthorized());
    como(1, "veterinario", get("/api/v1/inventario/productos")).andExpect(status().isForbidden());
    como(SIN_INVENTARIO, "clinica_admin", get("/api/v1/inventario/productos"))
        .andExpect(status().isUnprocessableEntity());
  }

  @Test
  void el_servicio_rechaza_conceptos_de_tipo_servicio_por_el_puerto() {
    InventarioService servicio =
        new InventarioService(
            org.mockito.Mockito.mock(InventarioRepository.class),
            (clinica, concepto) -> Optional.of(ConceptoInventario.Tipo.SERVICIO),
            Clock.systemUTC());
    assertThatThrownBy(
            () ->
                TenantContext.ejecutar(
                    1,
                    () -> {
                      servicio.configurarProducto(1, new ProductoRequest("pieza", 0, false));
                      return null;
                    }))
        .isInstanceOfSatisfying(
            InventarioException.class,
            excepcion -> {
              assertThat(excepcion.getEstado()).isEqualTo(HttpStatus.UNPROCESSABLE_CONTENT);
              assertThat(excepcion).hasMessageContaining("PRODUCTO");
            });
  }

  @Test
  void entrada_exige_caducidad_solo_si_el_producto_la_tiene() throws Exception {
    long caduca = IDS.incrementAndGet();
    configura(1, caduca, "frasco", true).andExpect(status().isOk());
    entrada(1, "recepcionista", caduca, "{\"cantidad\":2}")
        .andExpect(status().isUnprocessableEntity());
    entrada(
            1,
            "recepcionista",
            caduca,
            "{\"cantidad\":2,\"fechaCaducidad\":\"" + LocalDate.now().minusDays(1) + "\"}")
        .andExpect(status().isUnprocessableEntity());
    entrada(
            1,
            "recepcionista",
            caduca,
            "{\"cantidad\":2,\"fechaCaducidad\":\"" + LocalDate.now().plusDays(30) + "\"}")
        .andExpect(status().isCreated());
    long sinCaducar = IDS.incrementAndGet();
    configura(1, sinCaducar, "pieza", false).andExpect(status().isOk());
    entrada(1, "recepcionista", sinCaducar, "{\"cantidad\":1}").andExpect(status().isCreated());
  }

  @Test
  void entrada_bloquea_la_fila_producto_antes_de_actualizar_saldo() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "caja", false).andExpect(status().isOk());
    ExecutorService ejecutor = Executors.newSingleThreadExecutor();
    try (Connection conexion = POSTGRES.createConnection("")) {
      conexion.setAutoCommit(false);
      try (Statement sentencia = conexion.createStatement()) {
        sentencia.execute("SET search_path TO " + CLINICA_A);
        sentencia.executeUpdate(
            "UPDATE inventario_producto SET stock_minimo = stock_minimo WHERE concepto_id = " + id);
      }
      Future<MvcResult> peticion =
          ejecutor.submit(() -> entrada(1, "clinica_admin", id, "{\"cantidad\":1}").andReturn());
      assertThat(esperaLockDeInventario()).isTrue();
      conexion.commit();
      assertThat(peticion.get(5, TimeUnit.SECONDS).getResponse().getStatus()).isEqualTo(201);
    } finally {
      ejecutor.shutdownNow();
    }
  }

  private ResultActions configura(long clinica, long id, String unidad, boolean caduca)
      throws Exception {
    return como(
        clinica,
        "clinica_admin",
        put("/api/v1/inventario/productos/" + id)
            .contentType(MediaType.APPLICATION_JSON)
            .content(
                "{\"unidad\":\""
                    + unidad
                    + "\",\"stockMinimo\":0,\"tieneCaducidad\":"
                    + caduca
                    + "}"));
  }

  private ResultActions entrada(long clinica, String rol, long id, String cuerpo) throws Exception {
    return como(
        clinica,
        rol,
        post("/api/v1/inventario/productos/" + id + "/entradas")
            .contentType(MediaType.APPLICATION_JSON)
            .content(cuerpo));
  }

  private ResultActions como(long clinica, String rol, MockHttpServletRequestBuilder peticion)
      throws Exception {
    return mockMvc.perform(
        peticion.header(
            "Authorization", "Bearer " + tokens.emitir(AUTOR.toString(), clinica, List.of(rol))));
  }

  private static boolean esperaLockDeInventario() throws SQLException, InterruptedException {
    long limite = System.nanoTime() + TimeUnit.SECONDS.toNanos(3);
    while (System.nanoTime() < limite) {
      if ("true"
          .equals(
              consulta(
                  """
              SELECT EXISTS (
                  SELECT 1 FROM pg_stat_activity
                  WHERE wait_event_type = 'Lock'
                    AND query ILIKE '%inventario_producto%'
                    AND query ILIKE '%FOR UPDATE%'
              )::text
              """))) {
        return true;
      }
      Thread.sleep(20);
    }
    return false;
  }
}
