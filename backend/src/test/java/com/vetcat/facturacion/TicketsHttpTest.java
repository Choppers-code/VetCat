package com.vetcat.facturacion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.inventario.service.InventarioException;
import com.vetcat.inventario.service.InventarioFachada;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import com.vetcat.tenancy.TenantContext;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicLong;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.openpdf.text.pdf.PdfReader;
import org.openpdf.text.pdf.parser.PdfTextExtractor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Tickets de caja: borrador, cobro en efectivo y folio secuencial (FAC-002 a FAC-004). */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs",
      "spring.datasource.hikari.maximum-pool-size=30"
    })
@AutoConfigureMockMvc
class TicketsHttpTest {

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

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired InventarioFachada inventario;
  @Autowired JdbcTemplate jdbc;

  /** Conceptos de inventario únicos por prueba: los movimientos no se pueden borrar. */
  private static final AtomicLong CONCEPTOS = new AtomicLong(1_000_000);

  @BeforeEach
  void preparaLaClinica() {
    if (clinica == null) {
      clinica =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Caja",
                  "caja@vetcat.dev",
                  null,
                  "America/Mexico_City",
                  "Ana",
                  "caja@vetcat.dev"));
      Long plan =
          jdbc.queryForObject(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Con ventas') RETURNING id", Long.class);
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion)"
              + " VALUES (?, 'ventas'), (?, 'inventario')",
          plan,
          plan);
      jdbc.update("UPDATE catalogo.clinica SET plan_id = ? WHERE id = ?", plan, clinica.id());
    }
    Long planActual =
        jdbc.queryForObject(
            "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica.id());
    for (String funcion : List.of("ventas", "inventario")) {
      jdbc.update(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (?, ?)"
              + " ON CONFLICT DO NOTHING",
          planActual,
          funcion);
    }
    String e = clinica.esquema();
    // Los movimientos de inventario son inmutables incluso para TRUNCATE; en pruebas se
    // desactiva el trigger para que cada caso empiece sin referencias repetidas.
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
    // Reinicia las identidades: las pruebas usan los conceptos 1 y 2.
    jdbc.execute(
        "TRUNCATE "
            + e
            + ".pago, "
            + e
            + ".linea_ticket, "
            + e
            + ".ticket, "
            + e
            + ".consulta, "
            + e
            + ".mascota, "
            + e
            + ".propietario, "
            + e
            + ".concepto RESTART IDENTITY CASCADE");
    jdbc.update(
        "INSERT INTO "
            + e
            + ".concepto (nombre, tipo, precio) VALUES ('Consulta', 'SERVICIO', 250)");
    jdbc.update(
        "INSERT INTO " + e + ".concepto (nombre, tipo, precio) VALUES ('Vacuna', 'PRODUCTO', 150)");
  }

  private String como(String rol) {
    // El subject es un UUID: la cancelación lo guarda como autor y lo valida.
    return "Bearer "
        + tokens.emitir(
            UUID.nameUUIDFromBytes(("usuario-" + rol).getBytes()).toString(),
            clinica.id(),
            List.of(rol));
  }

  private String borrador(String lineas) {
    return "{\"lineas\":[" + lineas + "]}";
  }

  private long creaTicket(String lineas) throws Exception {
    return creaTicketCon(borrador(lineas));
  }

  private long creaTicketCon(String cuerpo) throws Exception {
    String respuesta =
        mockMvc
            .perform(
                post("/api/v1/tickets")
                    .contentType(MediaType.APPLICATION_JSON)
                    .content(cuerpo)
                    .header("Authorization", como("recepcionista")))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return ((Number) com.jayway.jsonpath.JsonPath.read(respuesta, "$.data.id")).longValue();
  }

  @Test
  void crea_el_borrador_con_sus_lineas_y_el_total() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":2},{\"conceptoId\":2,\"cantidad\":1}");

    mockMvc
        .perform(get("/api/v1/tickets/" + id).header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("BORRADOR"))
        .andExpect(jsonPath("$.data.total").value(650.0))
        .andExpect(jsonPath("$.data.folio").doesNotExist())
        .andExpect(jsonPath("$.data.lineas.length()").value(2));
  }

  @Test
  void cobra_en_efectivo_con_cambio_y_folio_secuencial() throws Exception {
    long primero = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    long segundo = creaTicket("{\"conceptoId\":2,\"cantidad\":1}");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + primero + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":300}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("PAGADO"))
        .andExpect(jsonPath("$.data.folio").value(1))
        .andExpect(jsonPath("$.data.cambio").value(50.0));

    mockMvc
        .perform(
            post("/api/v1/tickets/" + segundo + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":150}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.folio").value(2));
  }

  @Test
  void el_efectivo_insuficiente_no_cobra_y_el_segundo_cobro_da_409() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":100}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422));
  }

  @Test
  void cancela_un_ticket_cobrado_una_sola_vez() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error de cobro\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("CANCELADO"))
        .andExpect(jsonPath("$.data.folio").value(1));

    MvcResult cancelado =
        mockMvc
            .perform(
                get("/api/v1/tickets/" + id + "/comprobante.pdf")
                    .header("Authorization", como("recepcionista")))
            .andExpect(status().isOk())
            .andReturn();
    PdfReader lector = new PdfReader(cancelado.getResponse().getContentAsByteArray());
    assertThat(new PdfTextExtractor(lector).getTextFromPage(1))
        .contains("CANCELADO", "Error de cobro");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Otra vez\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
  }

  @Test
  void un_borrador_no_se_cancela() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
  }

  @Test
  void la_recepcionista_no_cancela_tickets() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":250}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"No me corresponde\"}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isForbidden())
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void edita_y_descarta_un_borrador() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");

    mockMvc
        .perform(
            put("/api/v1/tickets/" + id)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"lineas\":[{\"conceptoId\":2,\"cantidad\":2}]}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.total").value(300.0))
        .andExpect(jsonPath("$.data.lineas.length()").value(1));

    mockMvc
        .perform(delete("/api/v1/tickets/" + id).header("Authorization", como("recepcionista")))
        .andExpect(status().isNoContent());

    mockMvc
        .perform(get("/api/v1/tickets/" + id).header("Authorization", como("recepcionista")))
        .andExpect(status().isNotFound());
  }

  @Test
  void no_edita_ni_descarta_un_ticket_cobrado() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":300}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    mockMvc
        .perform(
            put("/api/v1/tickets/" + id)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"lineas\":[{\"conceptoId\":2,\"cantidad\":1}]}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422));
    mockMvc
        .perform(delete("/api/v1/tickets/" + id).header("Authorization", como("recepcionista")))
        .andExpect(status().is(422));
  }

  @Test
  void liga_un_ticket_a_propietario_y_consulta() throws Exception {
    String e = clinica.esquema();
    long propietario =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".propietario (nombre, telefono) VALUES ('Ana', '551234') RETURNING id",
            Long.class);
    long mascota =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".mascota (propietario_id, nombre, especie) VALUES (?, 'Luna', 'PERRO')"
                + " RETURNING id",
            Long.class,
            propietario);
    long otraMascota =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".mascota (propietario_id, nombre, especie) VALUES (?, 'Otra', 'GATO')"
                + " RETURNING id",
            Long.class,
            propietario);
    long consulta =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".consulta (mascota_id, veterinario_keycloak_id, estado, cerrada_en)"
                + " VALUES (?, ?, 'CERRADA', now()) RETURNING id",
            Long.class,
            mascota,
            UUID.randomUUID());

    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":1}],"
                        + "\"propietarioId\":"
                        + propietario
                        + ",\"mascotaId\":"
                        + mascota
                        + ",\"consultaId\":"
                        + consulta
                        + "}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.propietarioId").value(propietario))
        .andExpect(jsonPath("$.data.mascotaId").value(mascota))
        .andExpect(jsonPath("$.data.consultaId").value(consulta));

    // Con consulta la mascota se deriva de ella: una distinta responde 422 y no crea ticket.
    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":1}],\"consultaId\":"
                        + consulta
                        + ",\"mascotaId\":"
                        + otraMascota
                        + "}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
    assertThat(jdbc.queryForObject("SELECT count(*) FROM " + e + ".ticket", Integer.class))
        .isEqualTo(1);

    // La mascota del ticket tiene que ser del propietario indicado (VAC-006).
    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":1}],"
                        + "\"propietarioId\":999999,\"mascotaId\":"
                        + mascota
                        + "}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    long inactiva =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".mascota (propietario_id, nombre, especie, activo)"
                + " VALUES (?, 'Kira', 'GATO', false) RETURNING id",
            Long.class,
            propietario);
    long consultaInactiva =
        jdbc.queryForObject(
            "INSERT INTO "
                + e
                + ".consulta (mascota_id, veterinario_keycloak_id, estado, cerrada_en)"
                + " VALUES (?, ?, 'CERRADA', now()) RETURNING id",
            Long.class,
            inactiva,
            UUID.randomUUID());
    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(
                    "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":1}],"
                        + "\"consultaId\":"
                        + consultaInactiva
                        + "}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.propietarioId").value(propietario))
        .andExpect(jsonPath("$.data.consultaId").value(consultaInactiva));
  }

  @Test
  void lista_tickets_y_total_sin_cancelados() throws Exception {
    long uno = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    long dos = creaTicket("{\"conceptoId\":2,\"cantidad\":1}");
    long tres = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    creaTicket("{\"conceptoId\":2,\"cantidad\":1}");
    for (long id : new long[] {uno, dos, tres}) {
      mockMvc
          .perform(
              post("/api/v1/tickets/" + id + "/emitir")
                  .contentType(MediaType.APPLICATION_JSON)
                  .content("{\"recibido\":500}")
                  .header("Authorization", como("recepcionista")))
          .andExpect(status().isOk());
    }
    mockMvc
        .perform(
            post("/api/v1/tickets/" + tres + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());

    mockMvc
        .perform(get("/api/v1/tickets").header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets.length()").value(4))
        .andExpect(jsonPath("$.data.total").value(400.0));

    mockMvc
        .perform(
            get("/api/v1/tickets")
                .param("estado", "CANCELADO")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets.length()").value(1))
        .andExpect(jsonPath("$.data.total").value(0));

    mockMvc
        .perform(
            get("/api/v1/tickets")
                .param("folio", "1")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets.length()").value(1))
        .andExpect(jsonPath("$.data.tickets[0].folio").value(1));
  }

  @Test
  void lista_solo_los_borradores_con_lineas_pendientes_de_cobro() throws Exception {
    long pendiente = creaTicket("{\"conceptoId\":1,\"cantidad\":2}");
    long cobrado = creaTicket("{\"conceptoId\":2,\"cantidad\":1}");
    long cancelado = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    // Un borrador sin líneas no se puede cobrar: no se lista.
    jdbc.update("INSERT INTO " + clinica.esquema() + ".ticket (total) VALUES (0)");

    for (long id : new long[] {cobrado, cancelado}) {
      mockMvc
          .perform(
              post("/api/v1/tickets/" + id + "/emitir")
                  .contentType(MediaType.APPLICATION_JSON)
                  .content("{\"recibido\":500}")
                  .header("Authorization", como("recepcionista")))
          .andExpect(status().isOk());
    }
    mockMvc
        .perform(
            post("/api/v1/tickets/" + cancelado + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error de cobro\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());

    mockMvc
        .perform(get("/api/v1/tickets/pendientes").header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(pendiente))
        .andExpect(jsonPath("$.data[0].estado").value("BORRADOR"))
        .andExpect(jsonPath("$.data[0].origen").value("RECEPCION"))
        .andExpect(jsonPath("$.data[0].importe").value(500.0))
        .andExpect(jsonPath("$.data[0].conceptos.length()").value(1))
        .andExpect(jsonPath("$.data[0].conceptos[0].nombre").value("Consulta"))
        .andExpect(jsonPath("$.data[0].conceptos[0].cantidad").value(2))
        .andExpect(jsonPath("$.data[0].conceptos[0].precioUnitario").value(250.0))
        .andExpect(jsonPath("$.data[0].conceptos[0].subtotal").value(500.0));
  }

  @Test
  void filtra_los_pendientes_por_propietario_y_mascota() throws Exception {
    long ana = propietario("Ana");
    long luna = mascota(ana, "Luna");
    long michi = mascota(ana, "Michi");
    long beto = propietario("Beto");
    long rex = mascota(beto, "Rex");
    long deLuna =
        creaTicketCon(
            "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":1}],\"propietarioId\":"
                + ana
                + ",\"mascotaId\":"
                + luna
                + "}");
    long deMichi =
        creaTicketCon(
            "{\"lineas\":[{\"conceptoId\":1,\"cantidad\":2}],\"propietarioId\":"
                + ana
                + ",\"mascotaId\":"
                + michi
                + "}");
    long deRex =
        creaTicketCon(
            "{\"lineas\":[{\"conceptoId\":2,\"cantidad\":1}],\"propietarioId\":"
                + beto
                + ",\"mascotaId\":"
                + rex
                + "}");

    mockMvc
        .perform(
            get("/api/v1/tickets/pendientes")
                .param("propietarioId", String.valueOf(ana))
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].id").value(deLuna))
        .andExpect(jsonPath("$.data[1].id").value(deMichi));

    mockMvc
        .perform(
            get("/api/v1/tickets/pendientes")
                .param("mascotaId", String.valueOf(rex))
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(deRex));

    mockMvc
        .perform(
            get("/api/v1/tickets/pendientes")
                .param("propietarioId", String.valueOf(ana))
                .param("mascotaId", String.valueOf(michi))
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(deMichi));

    mockMvc
        .perform(
            get("/api/v1/tickets/pendientes")
                .param("propietarioId", String.valueOf(beto))
                .param("mascotaId", String.valueOf(luna))
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void los_pendientes_exigen_rol_de_caja_y_plan_de_ventas() throws Exception {
    creaTicket("{\"conceptoId\":1,\"cantidad\":1}");

    for (String rol : List.of("veterinario", "cliente")) {
      mockMvc
          .perform(get("/api/v1/tickets/pendientes").header("Authorization", como(rol)))
          .andExpect(status().isForbidden());
    }
    mockMvc.perform(get("/api/v1/tickets/pendientes")).andExpect(status().isUnauthorized());

    Long plan =
        jdbc.queryForObject(
            "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica.id());
    jdbc.update("DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'ventas'", plan);
    mockMvc
        .perform(get("/api/v1/tickets/pendientes").header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
  }

  @Test
  void un_pendiente_de_importe_cero_se_lista_sin_inventar_concepto_ni_precio() throws Exception {
    jdbc.update(
        "INSERT INTO "
            + clinica.esquema()
            + ".concepto (nombre, tipo, precio) VALUES ('Cortesía', 'SERVICIO', 0)");
    long id = creaTicket("{\"conceptoId\":3,\"cantidad\":1}");

    mockMvc
        .perform(get("/api/v1/tickets/pendientes").header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].id").value(id))
        .andExpect(jsonPath("$.data[0].importe").value(0))
        .andExpect(jsonPath("$.data[0].conceptos[0].nombre").value("Cortesía"))
        .andExpect(jsonPath("$.data[0].conceptos[0].precioUnitario").value(0));
  }

  private long propietario(String nombre) {
    return jdbc.queryForObject(
        "INSERT INTO "
            + clinica.esquema()
            + ".propietario (nombre, telefono) VALUES (?, '551234') RETURNING id",
        Long.class,
        nombre);
  }

  private long mascota(long propietarioId, String nombre) {
    return jdbc.queryForObject(
        "INSERT INTO "
            + clinica.esquema()
            + ".mascota (propietario_id, nombre, especie) VALUES (?, ?, 'PERRO') RETURNING id",
        Long.class,
        propietarioId,
        nombre);
  }

  @Test
  void el_veterinario_no_cobra_y_sin_token_401() throws Exception {
    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(borrador("{\"conceptoId\":1,\"cantidad\":1}"))
                .header("Authorization", como("veterinario")))
        .andExpect(status().isForbidden());
    mockMvc
        .perform(
            post("/api/v1/tickets")
                .contentType(MediaType.APPLICATION_JSON)
                .content(borrador("{\"conceptoId\":1,\"cantidad\":1}")))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void el_comprobante_sale_en_pdf_solo_de_un_ticket_cobrado() throws Exception {
    long id = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");

    mockMvc
        .perform(
            get("/api/v1/tickets/" + id + "/comprobante.pdf")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":300}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    MvcResult respuesta =
        mockMvc
            .perform(
                get("/api/v1/tickets/" + id + "/comprobante.pdf")
                    .header("Authorization", como("recepcionista")))
            .andExpect(status().isOk())
            .andExpect(header().string("Content-Type", "application/pdf"))
            .andExpect(header().string("Cache-Control", "no-store"))
            .andReturn();

    byte[] pdf = respuesta.getResponse().getContentAsByteArray();
    assertThat(pdf.length).isGreaterThan(500);
    assertThat(new String(pdf, 0, 4, StandardCharsets.US_ASCII)).isEqualTo("%PDF");
  }

  @Test
  void dos_cobros_simultaneos_reciben_folios_distintos_y_consecutivos() throws Exception {
    long uno = creaTicket("{\"conceptoId\":1,\"cantidad\":1}");
    long dos = creaTicket("{\"conceptoId\":2,\"cantidad\":1}");
    ExecutorService pool = Executors.newFixedThreadPool(2);
    CountDownLatch salida = new CountDownLatch(1);
    Callable<MvcResult> cobraUno =
        () -> {
          salida.await();
          return cobra(uno);
        };
    Callable<MvcResult> cobraDos =
        () -> {
          salida.await();
          return cobra(dos);
        };
    Future<MvcResult> primero = pool.submit(cobraUno);
    Future<MvcResult> segundo = pool.submit(cobraDos);
    salida.countDown();
    assertThat(primero.get(15, TimeUnit.SECONDS).getResponse().getStatus()).isEqualTo(200);
    assertThat(segundo.get(15, TimeUnit.SECONDS).getResponse().getStatus()).isEqualTo(200);
    pool.shutdownNow();

    assertThat(
            jdbc.queryForList(
                "SELECT folio FROM "
                    + clinica.esquema()
                    + ".ticket WHERE folio IS NOT NULL ORDER BY folio",
                Long.class))
        .containsExactly(1L, 2L);
  }

  @Test
  void el_ticket_descuenta_stock_y_la_cancelacion_lo_devuelve_una_sola_vez() throws Exception {
    long producto = productoControlado(10);
    long id = creaTicket("{\"conceptoId\":" + producto + ",\"cantidad\":3}");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":300}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());

    assertThat(existencia(producto)).isEqualTo(7);
    assertThat(movimientos(producto)).containsExactly("VENTA:-3:7:ticket:" + id);

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error de cobro\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());

    assertThat(existencia(producto)).isEqualTo(10);
    assertThat(movimientos(producto))
        .containsExactly("VENTA:-3:7:ticket:" + id, "DEVOLUCION:3:10:ticket:" + id);

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Otra vez\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().is(422));
    assertThat(movimientos(producto))
        .containsExactly("VENTA:-3:7:ticket:" + id, "DEVOLUCION:3:10:ticket:" + id);
  }

  @Test
  void devuelve_stock_aunque_el_plan_apague_inventario() throws Exception {
    long producto = productoControlado(5);
    long id = creaTicket("{\"conceptoId\":" + producto + ",\"cantidad\":2}");
    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":500}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk());
    assertThat(existencia(producto)).isEqualTo(3);

    Long plan =
        jdbc.queryForObject(
            "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica.id());
    jdbc.update(
        "DELETE FROM catalogo.plan_funcion WHERE plan_id = ? AND funcion = 'inventario'", plan);
    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/cancelar")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"motivo\":\"Error\"}")
                .header("Authorization", como("clinica_admin")))
        .andExpect(status().isOk());
    assertThat(existencia(producto)).isEqualTo(5);
  }

  @Test
  void sin_stock_suficiente_no_emite_ni_deja_un_descuento_parcial() throws Exception {
    long producto = productoControlado(1);
    long id = creaTicket("{\"conceptoId\":" + producto + ",\"cantidad\":2}");

    mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":500}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(
            jsonPath("$.message").value(org.hamcrest.Matchers.containsString("disponibles 1")));

    assertThat(existencia(producto)).isEqualTo(1);
    assertThat(
            jdbc.queryForObject(
                "SELECT count(*) FROM "
                    + clinica.esquema()
                    + ".movimiento_inventario WHERE referencia = ? AND concepto_id = ?",
                Integer.class,
                "ticket:" + id,
                producto))
        .isZero();
    mockMvc
        .perform(get("/api/v1/tickets/" + id).header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("BORRADOR"));
  }

  @Test
  void cincuenta_descuentos_simultaneos_sobre_diez_dejan_cero_y_nunca_negativo() throws Exception {
    String e = clinica.esquema();
    long producto = CONCEPTOS.incrementAndGet();
    jdbc.update(
        "INSERT INTO " + e + ".inventario_producto (concepto_id, unidad) VALUES (?, 'pieza')",
        producto);
    jdbc.update(
        "INSERT INTO "
            + e
            + ".entrada_inventario"
            + " (concepto_id, cantidad_recibida, restante, registrada_por)"
            + " VALUES (?, 10, 10, gen_random_uuid())",
        producto);

    int intentos = 50;
    ExecutorService pool = Executors.newFixedThreadPool(10);
    int exitos = 0;
    try {
      CountDownLatch salida = new CountDownLatch(1);
      List<Future<Boolean>> resultados = new ArrayList<>();
      for (int i = 0; i < intentos; i++) {
        String referencia = "prueba:" + i;
        resultados.add(
            pool.submit(
                () -> {
                  salida.await();
                  try {
                    TenantContext.ejecutar(
                        clinica.id(),
                        () -> {
                          inventario.descontar(
                              clinica.id(),
                              referencia,
                              List.of(new InventarioFachada.Linea(producto, 1)),
                              UUID.randomUUID());
                          return null;
                        });
                    return true;
                  } catch (InventarioException excepcion) {
                    return false;
                  }
                }));
      }
      salida.countDown();
      for (Future<Boolean> resultado : resultados) {
        if (resultado.get(60, TimeUnit.SECONDS)) {
          exitos++;
        }
      }
    } finally {
      pool.shutdownNow();
      pool.awaitTermination(10, TimeUnit.SECONDS);
    }

    assertThat(exitos).isEqualTo(10);
    assertThat(existencia(producto)).isZero();
    assertThat(
            jdbc.queryForObject(
                "SELECT MIN(restante) FROM " + e + ".entrada_inventario WHERE concepto_id = ?",
                Integer.class,
                producto))
        .isGreaterThanOrEqualTo(0);
    assertThat(
            jdbc.queryForList(
                "SELECT saldo FROM "
                    + e
                    + ".movimiento_inventario WHERE concepto_id = ? ORDER BY id",
                Integer.class,
                producto))
        .hasSize(10)
        .allMatch(saldo -> saldo >= 0);
  }

  /** Concepto PRODUCTO controlado con una entrada vigente de la existencia indicada. */
  private long productoControlado(int existencia) {
    long conceptoId = CONCEPTOS.incrementAndGet();
    String e = clinica.esquema();
    jdbc.update(
        "INSERT INTO "
            + e
            + ".concepto (id, nombre, tipo, precio) OVERRIDING SYSTEM VALUE"
            + " VALUES (?, ?, 'PRODUCTO', 100)",
        conceptoId,
        "Controlado " + conceptoId);
    jdbc.update(
        "INSERT INTO "
            + e
            + ".inventario_producto (concepto_id, unidad, tiene_caducidad)"
            + " VALUES (?, 'pieza', true)",
        conceptoId);
    jdbc.update(
        "INSERT INTO "
            + e
            + ".entrada_inventario"
            + " (concepto_id, fecha_caducidad, cantidad_recibida, restante, registrada_por)"
            + " VALUES (?, CURRENT_DATE + 30, ?, ?, gen_random_uuid())",
        conceptoId,
        existencia,
        existencia);
    return conceptoId;
  }

  private int existencia(long conceptoId) {
    return jdbc.queryForObject(
        "SELECT COALESCE(SUM(restante), 0) FROM "
            + clinica.esquema()
            + ".entrada_inventario WHERE concepto_id = ?",
        Integer.class,
        conceptoId);
  }

  private List<String> movimientos(long conceptoId) {
    return jdbc.queryForList(
        "SELECT tipo || ':' || cantidad || ':' || saldo || COALESCE(':' || referencia, '') FROM "
            + clinica.esquema()
            + ".movimiento_inventario WHERE concepto_id = ? ORDER BY id",
        String.class,
        conceptoId);
  }

  private MvcResult cobra(long id) throws Exception {
    return mockMvc
        .perform(
            post("/api/v1/tickets/" + id + "/emitir")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"recibido\":500}")
                .header("Authorization", como("recepcionista")))
        .andExpect(status().isOk())
        .andReturn();
  }
}
