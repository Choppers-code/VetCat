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

import com.jayway.jsonpath.JsonPath;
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
import java.util.Map;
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

  private static LocalDate fechaActualDb() throws SQLException {
    return LocalDate.parse(consulta("SELECT CURRENT_DATE::text"));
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
    long id = IDS.incrementAndGet();
    producto(CLINICA_A, id, "pieza");
    String entradaId =
        consulta(
            "INSERT INTO "
                + CLINICA_A
                + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
                + " VALUES ("
                + id
                + ", 2, 1, gen_random_uuid()) RETURNING id");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE "
                        + CLINICA_A
                        + ".entrada_inventario SET restante = -1 WHERE id = "
                        + entradaId))
        .hasMessageContaining("entrada_inventario_restante_valido");
    String movimientoId =
        consulta(
            "INSERT INTO "
                + CLINICA_A
                + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)"
                + " VALUES ("
                + id
                + ", 'AJUSTE', 1, 1, gen_random_uuid(), 'inventario inicial') RETURNING id");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)"
                        + " VALUES ("
                        + id
                        + ", 'AJUSTE', -1, -1, gen_random_uuid(), 'merma')"))
        .hasMessageContaining("movimiento_inventario_saldo_no_negativo");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO "
                        + CLINICA_A
                        + ".movimiento_inventario (concepto_id, tipo, cantidad, saldo, autor_keycloak_id)"
                        + " VALUES ("
                        + id
                        + ", 'AJUSTE', -1, 0, gen_random_uuid())"))
        .hasMessageContaining("movimiento_inventario_ajuste_con_motivo");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "UPDATE "
                        + CLINICA_A
                        + ".movimiento_inventario SET saldo = 2 WHERE id = "
                        + movimientoId))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(
            () ->
                ejecuta(
                    "DELETE FROM "
                        + CLINICA_A
                        + ".movimiento_inventario WHERE id = "
                        + movimientoId))
        .hasMessageContaining("inmutable");
    assertThatThrownBy(() -> ejecuta("TRUNCATE " + CLINICA_A + ".movimiento_inventario"))
        .hasMessageContaining("inmutable");
  }

  @Test
  void dos_esquemas_de_clinica_no_comparten_productos_ni_entradas() throws SQLException {
    long id = IDS.incrementAndGet();
    producto(CLINICA_A, id, "caja");
    producto(CLINICA_B, id, "frasco");
    ejecuta(
        "INSERT INTO "
            + CLINICA_A
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES ("
            + id
            + ", 3, 3, gen_random_uuid())");

    assertThat(
            consulta(
                "SELECT unidad FROM "
                    + CLINICA_A
                    + ".inventario_producto WHERE concepto_id = "
                    + id))
        .isEqualTo("caja");
    assertThat(
            consulta(
                "SELECT unidad FROM "
                    + CLINICA_B
                    + ".inventario_producto WHERE concepto_id = "
                    + id))
        .isEqualTo("frasco");
    assertThat(
            consulta(
                "SELECT count(*) FROM "
                    + CLINICA_A
                    + ".entrada_inventario WHERE concepto_id = "
                    + id))
        .isEqualTo("1");
    assertThat(
            consulta(
                "SELECT count(*) FROM "
                    + CLINICA_B
                    + ".entrada_inventario WHERE concepto_id = "
                    + id))
        .isEqualTo("0");
    ejecuta(
        "UPDATE "
            + CLINICA_A
            + ".inventario_producto SET unidad = 'paquete' WHERE concepto_id = "
            + id);
    assertThat(
            consulta(
                "SELECT unidad FROM "
                    + CLINICA_B
                    + ".inventario_producto WHERE concepto_id = "
                    + id))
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
  void http_ajusta_con_motivo_y_el_ultimo_saldo_coincide_con_existencia() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "caja", false).andExpect(status().isOk());
    entrada(1, "clinica_admin", id, "{\"cantidad\":5}").andExpect(status().isCreated());

    ajuste(1, "clinica_admin", id, "{\"cantidad\":-1}").andExpect(status().isUnprocessableEntity());
    ajuste(1, "clinica_admin", id, "{\"cantidad\":0,\"motivo\":\"conteo\"}")
        .andExpect(status().isUnprocessableEntity());
    ajuste(1, "clinica_admin", id, "{\"cantidad\":-6,\"motivo\":\"merma\"}")
        .andExpect(status().isUnprocessableEntity());
    ajuste(1, "clinica_admin", id, "{\"cantidad\":1,\"motivo\":\"   \"}")
        .andExpect(status().isUnprocessableEntity());
    movimientos(1, "clinica_admin", id)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));

    ajuste(1, "clinica_admin", id, "{\"cantidad\":3,\"motivo\":\"conteo fisico\"}")
        .andExpect(status().isCreated());
    ajuste(1, "clinica_admin", id, "{\"cantidad\":-2,\"motivo\":\"merma\"}")
        .andExpect(status().isCreated());
    movimientos(1, "clinica_admin", id)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].tipo").value("AJUSTE"))
        .andExpect(jsonPath("$.data[0].cantidad").value(-2))
        .andExpect(jsonPath("$.data[0].saldo").value(6))
        .andExpect(jsonPath("$.data[0].motivo").value("merma"))
        .andExpect(jsonPath("$.data[0].autor").value(AUTOR.toString()))
        .andExpect(jsonPath("$.data[1].cantidad").value(3))
        .andExpect(jsonPath("$.data[1].saldo").value(8))
        .andExpect(jsonPath("$.data[2].tipo").value("ENTRADA"))
        .andExpect(jsonPath("$.data[2].saldo").value(5));
    como(1, "clinica_admin", get("/api/v1/inventario/productos"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")].existencia").value(contains(6)));
  }

  @Test
  void http_lista_stock_bajo_por_clinica_y_exige_rol_y_plan() throws Exception {
    mockMvc
        .perform(get("/api/v1/inventario/alertas/stock-bajo"))
        .andExpect(status().isUnauthorized());
    como(1, "veterinario", get("/api/v1/inventario/alertas/stock-bajo"))
        .andExpect(status().isForbidden());
    como(SIN_INVENTARIO, "clinica_admin", get("/api/v1/inventario/alertas/stock-bajo"))
        .andExpect(status().isUnprocessableEntity());

    long id = IDS.incrementAndGet();
    configura(1, id, "frasco", false, 5).andExpect(status().isOk());
    entrada(1, "clinica_admin", id, "{\"cantidad\":5}").andExpect(status().isCreated());
    configura(2, id, "caja", false, 4).andExpect(status().isOk());
    entrada(2, "clinica_admin", id, "{\"cantidad\":8}").andExpect(status().isCreated());

    como(1, "clinica_admin", get("/api/v1/inventario/alertas/stock-bajo"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")].existencia").value(contains(5)))
        .andExpect(
            jsonPath("$.data[?(@.productoId == " + id + ")].stockMinimo").value(contains(5)));
    como(2, "clinica_admin", get("/api/v1/inventario/alertas/stock-bajo"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")]").value(empty()));
  }

  @Test
  void http_lista_caducidades_y_retirar_caducada_ajusta_la_entrada_y_el_saldo() throws Exception {
    mockMvc
        .perform(get("/api/v1/inventario/alertas/caducidades"))
        .andExpect(status().isUnauthorized());
    como(1, "veterinario", get("/api/v1/inventario/alertas/caducidades"))
        .andExpect(status().isForbidden());
    como(SIN_INVENTARIO, "clinica_admin", get("/api/v1/inventario/alertas/caducidades"))
        .andExpect(status().isUnprocessableEntity());

    long id = IDS.incrementAndGet();
    LocalDate hoy = fechaActualDb();
    configura(1, id, "frasco", true).andExpect(status().isOk());
    entrada(
            1,
            "clinica_admin",
            id,
            "{\"cantidad\":3,\"fechaCaducidad\":\"" + hoy.plusDays(20) + "\"}")
        .andExpect(status().isCreated());
    entrada(
            1,
            "clinica_admin",
            id,
            "{\"cantidad\":4,\"fechaCaducidad\":\"" + hoy.plusDays(10) + "\"}")
        .andExpect(status().isCreated());
    entrada(
            1,
            "clinica_admin",
            id,
            "{\"cantidad\":5,\"fechaCaducidad\":\"" + hoy.plusDays(31) + "\"}")
        .andExpect(status().isCreated());
    String entradaCaducada =
        consulta(
            "SELECT id FROM "
                + CLINICA_A
                + ".entrada_inventario WHERE concepto_id = "
                + id
                + " AND fecha_caducidad = CURRENT_DATE + 10");
    ejecuta(
        "UPDATE "
            + CLINICA_A
            + ".entrada_inventario SET fecha_caducidad = CURRENT_DATE - 1 WHERE id = "
            + entradaCaducada);

    String respuesta =
        como(1, "clinica_admin", get("/api/v1/inventario/alertas/caducidades"))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    List<Map<String, Object>> alertas =
        JsonPath.read(respuesta, "$.data[?(@.productoId == " + id + ")]");
    assertThat(alertas).hasSize(2);
    assertThat(alertas.get(0).get("entradaId").toString()).isEqualTo(entradaCaducada);
    assertThat(((Number) alertas.get(0).get("diasRestantes")).intValue()).isEqualTo(-1);
    assertThat(alertas.get(1).get("fechaCaducidad")).isEqualTo(hoy.plusDays(20).toString());
    assertThat(((Number) alertas.get(1).get("diasRestantes")).intValue()).isEqualTo(20);
    como(2, "clinica_admin", get("/api/v1/inventario/alertas/caducidades"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")]").value(empty()));

    como(1, "clinica_admin", post("/api/v1/inventario/entradas/" + entradaCaducada + "/retiro"))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.success").value(true));

    assertThat(
            consulta(
                "SELECT restante FROM "
                    + CLINICA_A
                    + ".entrada_inventario WHERE id = "
                    + entradaCaducada))
        .isEqualTo("0");
    movimientos(1, "clinica_admin", id)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[0].tipo").value("AJUSTE"))
        .andExpect(jsonPath("$.data[0].cantidad").value(-4))
        .andExpect(jsonPath("$.data[0].saldo").value(8))
        .andExpect(jsonPath("$.data[0].motivo").value("Retiro por caducidad"));
    como(1, "clinica_admin", get("/api/v1/inventario/productos"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[?(@.productoId == " + id + ")].existencia").value(contains(8)));
  }

  @Test
  void retiro_de_caducada_exige_rol_plan_y_bloquea_la_entrada() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "frasco", true).andExpect(status().isOk());
    entrada(
            1,
            "clinica_admin",
            id,
            "{\"cantidad\":2,\"fechaCaducidad\":\"" + LocalDate.now().plusDays(1) + "\"}")
        .andExpect(status().isCreated());
    String entradaId =
        consulta("SELECT id FROM " + CLINICA_A + ".entrada_inventario WHERE concepto_id = " + id);
    ejecuta(
        "UPDATE "
            + CLINICA_A
            + ".entrada_inventario SET fecha_caducidad = CURRENT_DATE - 1 WHERE id = "
            + entradaId);

    mockMvc
        .perform(post("/api/v1/inventario/entradas/" + entradaId + "/retiro"))
        .andExpect(status().isUnauthorized());
    como(1, "veterinario", post("/api/v1/inventario/entradas/" + entradaId + "/retiro"))
        .andExpect(status().isForbidden());
    como(
            SIN_INVENTARIO,
            "clinica_admin",
            post("/api/v1/inventario/entradas/" + entradaId + "/retiro"))
        .andExpect(status().isUnprocessableEntity());

    ExecutorService ejecutor = Executors.newSingleThreadExecutor();
    try (Connection conexion = POSTGRES.createConnection("")) {
      conexion.setAutoCommit(false);
      try (Statement sentencia = conexion.createStatement()) {
        sentencia.execute("SET search_path TO " + CLINICA_A);
        sentencia.executeUpdate(
            "UPDATE entrada_inventario SET restante = restante WHERE id = " + entradaId);
      }
      Future<MvcResult> peticion =
          ejecutor.submit(
              () ->
                  como(
                          1,
                          "clinica_admin",
                          post("/api/v1/inventario/entradas/" + entradaId + "/retiro"))
                      .andReturn());
      assertThat(esperaLockDeEntrada()).isTrue();
      conexion.commit();
      assertThat(peticion.get(5, TimeUnit.SECONDS).getResponse().getStatus()).isEqualTo(201);
    } finally {
      ejecutor.shutdownNow();
    }

    assertThat(
            consulta(
                "SELECT restante FROM "
                    + CLINICA_A
                    + ".entrada_inventario WHERE id = "
                    + entradaId))
        .isEqualTo("0");
  }

  @Test
  void http_aisla_el_historial_de_movimientos_entre_clinicas() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "caja", false).andExpect(status().isOk());
    entrada(1, "clinica_admin", id, "{\"cantidad\":3}").andExpect(status().isCreated());
    ajuste(1, "clinica_admin", id, "{\"cantidad\":-1,\"motivo\":\"merma\"}")
        .andExpect(status().isCreated());
    configura(2, id, "frasco", false).andExpect(status().isOk());
    entrada(2, "clinica_admin", id, "{\"cantidad\":7}").andExpect(status().isCreated());

    movimientos(1, "clinica_admin", id)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].tipo").value("AJUSTE"))
        .andExpect(jsonPath("$.data[0].saldo").value(2));
    movimientos(2, "clinica_admin", id)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].tipo").value("ENTRADA"))
        .andExpect(jsonPath("$.data[0].saldo").value(7));
  }

  @Test
  void http_ajustes_e_historial_exigen_rol_y_plan() throws Exception {
    mockMvc
        .perform(get("/api/v1/inventario/productos/1/movimientos"))
        .andExpect(status().isUnauthorized());
    como(1, "veterinario", get("/api/v1/inventario/productos/1/movimientos"))
        .andExpect(status().isForbidden());
    ajuste(1, "veterinario", 1, "{\"cantidad\":1,\"motivo\":\"conteo\"}")
        .andExpect(status().isForbidden());
    como(SIN_INVENTARIO, "clinica_admin", get("/api/v1/inventario/productos/1/movimientos"))
        .andExpect(status().isUnprocessableEntity());
    ajuste(SIN_INVENTARIO, "clinica_admin", 1, "{\"cantidad\":1,\"motivo\":\"conteo\"}")
        .andExpect(status().isUnprocessableEntity());
  }

  @Test
  void ajuste_bloquea_la_fila_producto_antes_de_actualizar_saldo() throws Exception {
    long id = IDS.incrementAndGet();
    configura(1, id, "caja", false).andExpect(status().isOk());
    entrada(1, "clinica_admin", id, "{\"cantidad\":1}").andExpect(status().isCreated());
    ExecutorService ejecutor = Executors.newSingleThreadExecutor();
    try (Connection conexion = POSTGRES.createConnection("")) {
      conexion.setAutoCommit(false);
      try (Statement sentencia = conexion.createStatement()) {
        sentencia.execute("SET search_path TO " + CLINICA_A);
        sentencia.executeUpdate(
            "UPDATE inventario_producto SET stock_minimo = stock_minimo WHERE concepto_id = " + id);
      }
      Future<MvcResult> peticion =
          ejecutor.submit(
              () ->
                  ajuste(1, "clinica_admin", id, "{\"cantidad\":1,\"motivo\":\"conteo\"}")
                      .andReturn());
      assertThat(esperaLockDeInventario()).isTrue();
      conexion.commit();
      assertThat(peticion.get(5, TimeUnit.SECONDS).getResponse().getStatus()).isEqualTo(201);
    } finally {
      ejecutor.shutdownNow();
    }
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
    return configura(clinica, id, unidad, caduca, 0);
  }

  private ResultActions configura(
      long clinica, long id, String unidad, boolean caduca, int stockMinimo) throws Exception {
    return como(
        clinica,
        "clinica_admin",
        put("/api/v1/inventario/productos/" + id)
            .contentType(MediaType.APPLICATION_JSON)
            .content(
                "{\"unidad\":\""
                    + unidad
                    + "\",\"stockMinimo\":"
                    + stockMinimo
                    + ",\"tieneCaducidad\":"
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

  private ResultActions ajuste(long clinica, String rol, long id, String cuerpo) throws Exception {
    return como(
        clinica,
        rol,
        post("/api/v1/inventario/productos/" + id + "/ajustes")
            .contentType(MediaType.APPLICATION_JSON)
            .content(cuerpo));
  }

  private ResultActions movimientos(long clinica, String rol, long id) throws Exception {
    return como(clinica, rol, get("/api/v1/inventario/productos/" + id + "/movimientos"));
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

  private static boolean esperaLockDeEntrada() throws SQLException, InterruptedException {
    long limite = System.nanoTime() + TimeUnit.SECONDS.toNanos(3);
    while (System.nanoTime() < limite) {
      if ("true"
          .equals(
              consulta(
                  """
              SELECT EXISTS (
                  SELECT 1 FROM pg_stat_activity
                  WHERE wait_event_type = 'Lock'
                    AND query ILIKE '%entrada_inventario%'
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
