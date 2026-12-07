package com.vetcat.reportes;

import static org.hamcrest.Matchers.containsString;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Reporte de productos (REP-004): más vendidos, stock bajo, aislamiento y roles. */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class ReporteProductosHttpTest {

  private static final String RUTA = "/api/v1/reportes/productos";
  private static final String STOCK_BAJO = "/api/v1/inventario/alertas/stock-bajo";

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
    try (Connection c = POSTGRES.createConnection("");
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
  }

  private static ClinicaResponse clinica;
  private static ClinicaResponse otra;
  private static Long plan;

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;

  @BeforeEach
  void prepara() {
    if (clinica == null) {
      clinica =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Productos",
                  "productos@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "productos@vetcat.dev"));
      otra =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Otra clínica",
                  "otra@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Bea",
                  "otra@vetcat.dev"));
      plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con reportes, ventas e inventario')"
                  + " RETURNING id",
              Long.class);
      jdbc.update(
          "UPDATE catalogo.clinica SET plan_id = ? WHERE id IN (?, ?)",
          plan,
          clinica.id(),
          otra.id());
    }
    for (String funcion : List.of("reportes", "ventas", "inventario")) {
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, ?)"
              + " ON CONFLICT DO NOTHING",
          plan,
          funcion);
    }
    limpia(clinica);
    limpia(otra);
  }

  /** Los movimientos de inventario son inmutables incluso para TRUNCATE. */
  private void limpia(ClinicaResponse c) {
    String e = c.esquema();
    jdbc.execute("ALTER TABLE " + e + ".movimiento_inventario DISABLE TRIGGER USER");
    jdbc.execute(
        "TRUNCATE "
            + e
            + ".movimiento_inventario, "
            + e
            + ".entrada_inventario, "
            + e
            + ".inventario_producto RESTART IDENTITY CASCADE");
    jdbc.execute("ALTER TABLE " + e + ".movimiento_inventario ENABLE TRIGGER USER");
    jdbc.execute(
        "TRUNCATE "
            + e
            + ".pago, "
            + e
            + ".linea_ticket, "
            + e
            + ".ticket, "
            + e
            + ".concepto RESTART IDENTITY CASCADE");
  }

  private String como(String rol, ClinicaResponse c) {
    return "Bearer " + tokens.emitir("usuario-" + rol, c.id(), List.of(rol));
  }

  private long concepto(ClinicaResponse c, String nombre, String tipo) {
    return jdbc.queryForObject(
        "INSERT INTO "
            + c.esquema()
            + ".concepto (nombre, tipo, precio) VALUES (?, ?, 10)"
            + " RETURNING id",
        Long.class,
        nombre,
        tipo);
  }

  private void ticket(
      ClinicaResponse c, long folio, String emitidoEn, String estado, long[][] lineas) {
    String e = c.esquema();
    long ticketId =
        jdbc.queryForObject(
            "INSERT INTO " + e + ".ticket (estado, total) VALUES ('BORRADOR', 0) RETURNING id",
            Long.class);
    for (long[] linea : lineas) {
      jdbc.update(
          "INSERT INTO "
              + e
              + ".linea_ticket"
              + " (ticket_id, concepto_id, nombre, cantidad, precio_unitario, subtotal)"
              + " VALUES (?, ?, 'Línea', ?, 10, ?)",
          ticketId,
          linea[0],
          (int) linea[1],
          10 * linea[1]);
    }
    jdbc.update(
        "UPDATE "
            + e
            + ".ticket SET estado = 'PAGADO', folio = ?,"
            + " emitido_en = ?::timestamptz, total = 100 WHERE id = ?",
        folio,
        emitidoEn,
        ticketId);
    if ("CANCELADO".equals(estado)) {
      jdbc.update(
          "UPDATE "
              + e
              + ".ticket SET estado = 'CANCELADO', cancelado_en = now(),"
              + " cancelado_por = ?, motivo_cancelacion = 'Error' WHERE id = ?",
          UUID.randomUUID(),
          ticketId);
    }
  }

  private void entrada(ClinicaResponse c, long producto, int cantidad) {
    jdbc.update(
        "INSERT INTO "
            + c.esquema()
            + ".entrada_inventario (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (?, ?, ?, ?)",
        producto,
        cantidad,
        cantidad,
        UUID.randomUUID());
  }

  private void productoControlado(ClinicaResponse c, long producto, int minimo) {
    jdbc.update(
        "INSERT INTO "
            + c.esquema()
            + ".inventario_producto (concepto_id, unidad, stock_minimo)"
            + " VALUES (?, 'pieza', ?)",
        producto,
        minimo);
  }

  @Test
  void suma_solo_productos_pagados_de_la_clinica_del_token() throws Exception {
    long alimento = concepto(clinica, "Alimento", "PRODUCTO");
    long juguete = concepto(clinica, "Juguete", "PRODUCTO");
    long consulta = concepto(clinica, "Consulta", "SERVICIO");
    ticket(
        clinica,
        1,
        "2026-12-01T10:00:00-06",
        "PAGADO",
        new long[][] {{alimento, 2}, {juguete, 1}, {consulta, 5}});
    ticket(clinica, 2, "2026-12-02T10:00:00-06", "CANCELADO", new long[][] {{alimento, 10}});
    long ajeno = concepto(otra, "Alimento ajeno", "PRODUCTO");
    ticket(otra, 1, "2026-12-01T10:00:00-06", "PAGADO", new long[][] {{ajeno, 7}});

    String cuerpo =
        mockMvc
            .perform(
                get(RUTA)
                    .param("desde", "2026-12-01")
                    .param("hasta", "2026-12-31")
                    .header("Authorization", como("clinica_admin", clinica)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.masVendidos.length()").value(2))
            .andExpect(jsonPath("$.data.masVendidos[0].productoId").value((int) alimento))
            .andExpect(jsonPath("$.data.masVendidos[0].nombre").value("Alimento"))
            .andExpect(jsonPath("$.data.masVendidos[0].cantidadVendida").value(2))
            .andExpect(jsonPath("$.data.masVendidos[1].productoId").value((int) juguete))
            .andExpect(jsonPath("$.data.masVendidos[1].cantidadVendida").value(1))
            .andReturn()
            .getResponse()
            .getContentAsString();
    org.assertj.core.api.Assertions.assertThat(cuerpo)
        .doesNotContain("mascota", "propietario", "expediente", "consulta");
  }

  @Test
  void una_venta_de_las_23_30_del_ultimo_dia_cuenta_en_su_dia() throws Exception {
    long producto = concepto(clinica, "Alimento nocturno", "PRODUCTO");
    ticket(clinica, 1, "2026-12-31T23:30:00-06", "PAGADO", new long[][] {{producto, 1}});

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-31")
                .param("hasta", "2026-12-31")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.masVendidos.length()").value(1))
        .andExpect(jsonPath("$.data.masVendidos[0].cantidadVendida").value(1));

    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2027-01-01")
                .param("hasta", "2027-01-01")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.masVendidos").isEmpty());
  }

  @Test
  void stock_bajo_coincide_con_inv007_y_sale_al_superar_el_minimo() throws Exception {
    long producto = concepto(clinica, "Shampoo", "PRODUCTO");
    productoControlado(clinica, producto, 5);
    entrada(clinica, producto, 5);
    long ajeno = concepto(otra, "Shampoo ajeno", "PRODUCTO");
    productoControlado(otra, ajeno, 5);
    entrada(otra, ajeno, 1);

    String alertas =
        mockMvc
            .perform(get(STOCK_BAJO).header("Authorization", como("clinica_admin", clinica)))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String reporte =
        mockMvc
            .perform(
                get(RUTA)
                    .param("desde", "2026-12-01")
                    .param("hasta", "2026-12-31")
                    .header("Authorization", como("clinica_admin", clinica)))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.stockBajo.length()").value(1))
            .andExpect(jsonPath("$.data.stockBajo[0].productoId").value((int) producto))
            .andExpect(jsonPath("$.data.stockBajo[0].existencia").value(5))
            .andExpect(jsonPath("$.data.stockBajo[0].stockMinimo").value(5))
            .andReturn()
            .getResponse()
            .getContentAsString();
    assertEquals(
        (Object) JsonPath.read(alertas, "$.data"),
        (Object) JsonPath.read(reporte, "$.data.stockBajo"));

    entrada(clinica, producto, 1);
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-31")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.stockBajo").isEmpty());
  }

  @Test
  void sin_inventario_responde_funcion_no_disponible() throws Exception {
    jdbc.update(
        "DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'inventario'", plan);
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-31")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.message").value(containsString("inventario")));
  }

  @Test
  void sin_reportes_el_reporte_falla() throws Exception {
    jdbc.update(
        "DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'reportes'", plan);
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-01")
                .param("hasta", "2026-12-31")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void solo_el_admin_y_sin_token_401() throws Exception {
    for (String rol : List.of("veterinario", "recepcionista", "cliente", "super_admin")) {
      mockMvc
          .perform(
              get(RUTA)
                  .param("desde", "2026-12-01")
                  .param("hasta", "2026-12-31")
                  .header("Authorization", como(rol, clinica)))
          .andExpect(status().isForbidden());
    }
    mockMvc
        .perform(get(RUTA).param("desde", "2026-12-01").param("hasta", "2026-12-31"))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void rango_invalido_422() throws Exception {
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2026-12-31")
                .param("hasta", "2026-12-01")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().is(422));
    mockMvc
        .perform(
            get(RUTA)
                .param("desde", "2025-01-01")
                .param("hasta", "2026-12-01")
                .header("Authorization", como("clinica_admin", clinica)))
        .andExpect(status().is(422));
  }
}
