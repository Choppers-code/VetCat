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
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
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

/**
 * Aplicación y corrección de vacunas con dos clínicas reales (VAC-002 a VAC-004): cálculo, ajuste,
 * validaciones, versiones, concurrencia, roles y aislamiento de tenant.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class VacunasAplicacionesHttpTest {

  private static final String APLICACIONES = "/api/v1/vacunas/aplicaciones";
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID VET_A = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000001");
  private static final UUID VET_A2 = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000002");
  private static final UUID VET_B = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000003");

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static HikariDataSource pool;
  private static ClinicaPrueba clinicaA;
  private static ClinicaPrueba clinicaB;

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
    ejecuta("CREATE SCHEMA catalogo");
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
    clinicaA = registraClinica(estados, migrador, "Vacunas A");
    clinicaB = registraClinica(estados, migrador, "Vacunas B");
  }

  @AfterAll
  static void cierraPool() {
    if (pool != null) {
      pool.close();
    }
  }

  /**
   * Cada clínica arranca con Luna (1, perro), Michi (2, gata) y Vieja (3, perra inactiva), más las
   * vacunas Rabia (1, perro, 365), Felina (2, gata, 180) y Apagada (3, perro, 30, inactiva).
   */
  @BeforeEach
  void preparaDosClinicas() throws SQLException {
    for (ClinicaPrueba clinica : List.of(clinicaA, clinicaB)) {
      String esquema = clinica.esquema();
      // Los movimientos de inventario son inmutables incluso para TRUNCATE; el trigger se
      // vuelve a encender aunque el TRUNCATE falle.
      ejecuta("ALTER TABLE %s.movimiento_inventario DISABLE TRIGGER USER".formatted(esquema));
      try {
        ejecuta(
            ("TRUNCATE %1$s.movimiento_inventario, %1$s.entrada_inventario,"
                    + " %1$s.inventario_producto, %1$s.pago, %1$s.linea_ticket, %1$s.ticket,"
                    + " %1$s.concepto, %1$s.vacuna_aplicada_version, %1$s.vacuna_aplicada,"
                    + " %1$s.vacuna_catalogo, %1$s.mascota, %1$s.propietario"
                    + " RESTART IDENTITY CASCADE")
                .formatted(esquema));
      } finally {
        ejecuta("ALTER TABLE %s.movimiento_inventario ENABLE TRIGGER USER".formatted(esquema));
      }
      ejecuta("DELETE FROM catalogo.usuario_clinica WHERE clinica_id = " + clinica.id());
    }
    // Cada prueba decide qué funciones de plan enciende.
    ejecuta(
        "UPDATE catalogo.clinica SET plan_id = NULL WHERE id IN ("
            + clinicaA.id()
            + ", "
            + clinicaB.id()
            + ")");
    membresia(VET_A, clinicaA);
    membresia(VET_A2, clinicaA);
    membresia(VET_B, clinicaB);

    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111')"
            .formatted(clinicaA.esquema()));
    ejecuta(
        ("INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES"
                + " (1, 'Luna', 'PERRO'), (1, 'Michi', 'GATO'), (1, 'Vieja', 'PERRO')")
            .formatted(clinicaA.esquema()));
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 3".formatted(clinicaA.esquema()));
    ejecuta(
        ("INSERT INTO %s.concepto (nombre, tipo, precio) VALUES"
                + " ('Vacuna', 'PRODUCTO', 150), ('Consulta', 'SERVICIO', 250)")
            .formatted(clinicaA.esquema()));
    ejecuta(
        ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias, concepto_id) VALUES"
                + " ('Rabia', 'PERRO', 365, 1), ('Felina', 'GATO', 180, null),"
                + " ('Apagada', 'PERRO', 30, null)")
            .formatted(clinicaA.esquema()));
    ejecuta(
        "UPDATE %s.vacuna_catalogo SET activo = false WHERE id = 3".formatted(clinicaA.esquema()));

    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Beto', '5522222222')"
            .formatted(clinicaB.esquema()));
    ejecuta(
        ("INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES"
                + " (1, 'Nube', 'GATO'), (1, 'Rex', 'PERRO')")
            .formatted(clinicaB.esquema()));
    ejecuta(
        ("INSERT INTO %s.concepto (nombre, tipo, precio) VALUES" + " ('Vacuna B', 'PRODUCTO', 200)")
            .formatted(clinicaB.esquema()));
    ejecuta(
        ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias, concepto_id) VALUES"
                + " ('Rabia B', 'PERRO', 365, 1), ('Felina B', 'GATO', 180, null)")
            .formatted(clinicaB.esquema()));
  }

  @Test
  void registra_la_aplicacion_y_calcula_la_proxima_dosis_sumando_dias() throws Exception {
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null)
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.proximaDosisCalculada").value("2027-01-10"))
        .andExpect(jsonPath("$.data.proximaDosis").value("2027-01-10"))
        .andExpect(jsonPath("$.data.proximaDosisAjustada").value(false))
        .andExpect(jsonPath("$.data.version").value(1));

    assertThat(valor("SELECT intervalo_dias FROM " + clinicaA.esquema() + ".vacuna_aplicada"))
        .isEqualTo("365");
    assertThat(
            valor(
                "SELECT autor_keycloak_id FROM %s.vacuna_aplicada_version WHERE numero = 1"
                    .formatted(clinicaA.esquema())))
        .isEqualTo(VET_A.toString());
  }

  @Test
  void conserva_el_calculo_al_ajustar_y_rechaza_un_ajuste_no_posterior() throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", "2027-02-01"));
    assertThat(
            valor(
                ("SELECT proxima_dosis_calculada || ',' || proxima_dosis || ','"
                        + " || proxima_dosis_ajustada FROM %s.vacuna_aplicada WHERE id = %d")
                    .formatted(clinicaA.esquema(), id)))
        .isEqualTo("2027-01-10,2027-02-01,true");

    for (String proxima : List.of("2026-01-10", "2026-01-09")) {
      aplica(VET_A, clinicaA, 1, 1, "2026-01-10", proxima)
          .andExpect(status().isUnprocessableEntity());
    }
    assertThat(cuenta(clinicaA, "vacuna_aplicada", "true")).isEqualTo("1");
  }

  @Test
  void editar_el_intervalo_del_catalogo_no_cambia_la_aplicacion_ni_su_correccion()
      throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));
    ejecuta(
        "UPDATE %s.vacuna_catalogo SET intervalo_dias = 30 WHERE id = 1"
            .formatted(clinicaA.esquema()));
    assertThat(
            valor(
                "SELECT proxima_dosis_calculada FROM %s.vacuna_aplicada WHERE id = %d"
                    .formatted(clinicaA.esquema(), id)))
        .isEqualTo("2027-01-10");

    corrige(VET_A, id, 1, "2026-02-01", null)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.id").value(id))
        .andExpect(jsonPath("$.data.version").value(2))
        .andExpect(jsonPath("$.data.proximaDosisCalculada").value("2027-02-01"));
    assertThat(
            valor(
                "SELECT intervalo_dias FROM %s.vacuna_aplicada_version WHERE numero = 2"
                    .formatted(clinicaA.esquema())))
        .isEqualTo("365");
  }

  @Test
  void no_aplica_a_mascota_inactiva_vacuna_inactiva_ni_especie_incompatible() throws Exception {
    aplica(VET_A, clinicaA, 3, 1, "2026-01-10", null).andExpect(status().isNotFound());
    aplica(VET_A, clinicaA, 1, 3, "2026-01-10", null).andExpect(status().isUnprocessableEntity());
    aplica(VET_A, clinicaA, 2, 1, "2026-01-10", null).andExpect(status().isUnprocessableEntity());
    assertThat(cuenta(clinicaA, "vacuna_aplicada", "true")).isEqualTo("0");
  }

  @Test
  void no_acepta_una_fecha_futura_en_la_zona_de_la_clinica() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    aplica(VET_A, clinicaA, 1, 1, hoy.plusDays(1).toString(), null)
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.containsString("futura")));
    aplica(VET_A, clinicaA, 1, 1, hoy.toString(), null).andExpect(status().isCreated());
  }

  @Test
  void cada_correccion_guarda_una_version_nueva_y_conserva_autor_y_fecha() throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));

    corrige(VET_A2, id, 1, "2026-02-01", "2027-03-01")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.version").value(2))
        .andExpect(jsonPath("$.data.proximaDosisCalculada").value("2027-02-01"))
        .andExpect(jsonPath("$.data.proximaDosis").value("2027-03-01"))
        .andExpect(jsonPath("$.data.proximaDosisAjustada").value(true));

    assertThat(
            valor(
                ("SELECT autor_keycloak_id || ',' || fecha_aplicacion FROM"
                        + " %s.vacuna_aplicada_version WHERE numero = 1")
                    .formatted(clinicaA.esquema())))
        .isEqualTo(VET_A + ",2026-01-10");
    assertThat(
            valor(
                "SELECT autor_keycloak_id FROM %s.vacuna_aplicada_version WHERE numero = 2"
                    .formatted(clinicaA.esquema())))
        .isEqualTo(VET_A2.toString());

    // La versión base 1 ya no es la última.
    corrige(VET_A, id, 1, "2026-03-01", null).andExpect(status().isConflict());
    assertThat(cuenta(clinicaA, "vacuna_aplicada_version", "vacuna_aplicada_id = " + id))
        .isEqualTo("2");
  }

  @Test
  void en_una_correccion_no_cambian_mascota_ni_vacuna_y_version_base_es_obligatoria()
      throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));

    como(
            VET_A,
            "veterinario",
            clinicaA,
            put(APLICACIONES + "/" + id),
            correccion(1, 2, 1, "2026-01-10", null))
        .andExpect(status().isUnprocessableEntity());
    como(
            VET_A,
            "veterinario",
            clinicaA,
            put(APLICACIONES + "/" + id),
            correccion(2, 1, 1, "2026-01-10", null))
        .andExpect(status().isUnprocessableEntity());
    como(
            VET_A,
            "veterinario",
            clinicaA,
            put(APLICACIONES + "/" + id),
            "{\"mascotaId\":1,\"vacunaId\":1,\"fechaAplicacion\":\"2026-01-10\"}")
        .andExpect(status().isUnprocessableEntity());
    // El ajuste se valida contra la fecha nueva, no contra la anterior.
    corrige(VET_A, id, 1, "2026-05-01", "2026-04-01").andExpect(status().isUnprocessableEntity());

    assertThat(cuenta(clinicaA, "vacuna_aplicada_version", "true")).isEqualTo("1");
  }

  @Test
  void dos_correcciones_desde_la_misma_version_solo_guardan_una() throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));
    List<Integer> estados = enParalelo(2, () -> estado(corrige(VET_A, id, 1, "2026-02-01", null)));
    assertThat(estados).containsExactlyInAnyOrder(200, 409);
    assertThat(cuenta(clinicaA, "vacuna_aplicada_version", "vacuna_aplicada_id = " + id))
        .isEqualTo("2");
  }

  @ParameterizedTest(name = "{0} no aplica ni corrige")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "cliente", "super_admin"})
  void solo_el_veterinario_aplica_y_corrige(String rol) throws Exception {
    long id = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));
    UUID persona = UUID.randomUUID();
    como(persona, rol, clinicaA, post(APLICACIONES), cuerpo(1, 1, "2026-01-11", null))
        .andExpect(status().isForbidden());
    como(
            persona,
            rol,
            clinicaA,
            put(APLICACIONES + "/" + id),
            correccion(1, 1, 1, "2026-01-11", null))
        .andExpect(status().isForbidden());
    mockMvc.perform(post(APLICACIONES)).andExpect(status().isUnauthorized());
    mockMvc.perform(put(APLICACIONES + "/1")).andExpect(status().isUnauthorized());
    assertThat(cuenta(clinicaA, "vacuna_aplicada", "true")).isEqualTo("1");
    assertThat(cuenta(clinicaA, "vacuna_aplicada_version", "true")).isEqualTo("1");
  }

  @Test
  void una_aplicacion_de_otra_clinica_no_se_ve_ni_se_corrige() throws Exception {
    long enB = idDe(aplica(VET_B, clinicaB, 1, 2, "2026-03-01", null));

    como(
            VET_A,
            "veterinario",
            clinicaA,
            put(APLICACIONES + "/" + enB),
            correccion(1, 2, 1, "2026-03-02", null))
        .andExpect(status().isNotFound());
    // Los mismos identificadores existen en B y se borran en A: no se alcanzan desde el otro
    // esquema.
    ejecuta("DELETE FROM " + clinicaA.esquema() + ".mascota WHERE id = 1");
    ejecuta("DELETE FROM " + clinicaA.esquema() + ".vacuna_catalogo WHERE id = 1");
    aplica(VET_A, clinicaA, 1, 1, "2026-03-01", null).andExpect(status().isNotFound());

    assertThat(cuenta(clinicaB, "vacuna_aplicada", "true")).isEqualTo("1");
    assertThat(valor("SELECT fecha_aplicacion FROM " + clinicaB.esquema() + ".vacuna_aplicada"))
        .isEqualTo("2026-03-01");
  }

  // --- VAC-006: cargo pendiente para recepción y stock al emitir ---

  @Test
  void la_aplicacion_con_concepto_y_plan_ventas_deja_un_borrador_sin_cobro_ni_stock()
      throws Exception {
    asignaPlan(clinicaA, "ventas", "inventario");
    productoControlado(clinicaA, 1, 10);

    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());

    assertThat(cuenta(clinicaA, "ticket", "true")).isEqualTo("1");
    assertThat(
            valor(
                ("SELECT estado || ',' || COALESCE(folio::text, '') || ',' || propietario_id"
                        + " || ',' || mascota_id || ',' || total FROM %s.ticket")
                    .formatted(clinicaA.esquema())))
        .isEqualTo("BORRADOR,,1,1,150.00");
    assertThat(
            valor(
                "SELECT concepto_id || ',' || cantidad || ',' || nombre FROM %s.linea_ticket"
                    .formatted(clinicaA.esquema())))
        .isEqualTo("1,1,Vacuna");
    assertThat(cuenta(clinicaA, "pago", "true")).isEqualTo("0");
    assertThat(cuenta(clinicaA, "movimiento_inventario", "true")).isEqualTo("0");
    assertThat(existencia(clinicaA, 1)).isEqualTo(10);

    long ticket = ticketId(clinicaA);
    emite(UUID.randomUUID(), clinicaA, ticket).andExpect(status().isOk());

    assertThat(existencia(clinicaA, 1)).isEqualTo(9);
    assertThat(
            valor(
                ("SELECT tipo || ':' || cantidad || ':' || saldo || ':' || referencia"
                        + " FROM %s.movimiento_inventario")
                    .formatted(clinicaA.esquema())))
        .isEqualTo("VENTA:-1:9:ticket:" + ticket);
  }

  @Test
  void sin_inventario_el_borrador_se_emite_sin_tocar_stock() throws Exception {
    asignaPlan(clinicaA, "ventas");
    productoControlado(clinicaA, 1, 10);
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());

    emite(UUID.randomUUID(), clinicaA, ticketId(clinicaA)).andExpect(status().isOk());

    assertThat(existencia(clinicaA, 1)).isEqualTo(10);
    assertThat(cuenta(clinicaA, "movimiento_inventario", "true")).isEqualTo("0");
  }

  @Test
  void sin_ventas_o_sin_concepto_no_deja_borrador() throws Exception {
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());
    assertThat(cuenta(clinicaA, "ticket", "true")).isEqualTo("0");

    asignaPlan(clinicaA, "ventas");
    aplica(VET_A, clinicaA, 2, 2, "2026-01-10", null).andExpect(status().isCreated());
    assertThat(cuenta(clinicaA, "ticket", "true")).isEqualTo("0");
  }

  @Test
  void una_correccion_no_duplica_el_cargo() throws Exception {
    asignaPlan(clinicaA, "ventas");
    long aplicacion = idDe(aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null));
    long ticket = ticketId(clinicaA);

    corrige(VET_A, aplicacion, 1, "2026-01-11", null).andExpect(status().isOk());

    assertThat(cuenta(clinicaA, "ticket", "true")).isEqualTo("1");
    assertThat(ticketId(clinicaA)).isEqualTo(ticket);
    assertThat(cuenta(clinicaA, "linea_ticket", "true")).isEqualTo("1");
  }

  @Test
  void el_veterinario_deja_el_borrador_pero_no_lo_cobra() throws Exception {
    asignaPlan(clinicaA, "ventas");
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());
    long ticket = ticketId(clinicaA);

    como(
            VET_A,
            "veterinario",
            clinicaA,
            post("/api/v1/tickets/" + ticket + "/emitir"),
            "{\"recibido\":1000}")
        .andExpect(status().isForbidden());
    mockMvc
        .perform(post("/api/v1/tickets/" + ticket + "/emitir"))
        .andExpect(status().isUnauthorized());

    emite(UUID.randomUUID(), clinicaA, ticket).andExpect(status().isOk());
    assertThat(valor("SELECT estado FROM " + clinicaA.esquema() + ".ticket")).isEqualTo("PAGADO");
  }

  @Test
  void el_listado_de_borradores_no_mezcla_clinicas() throws Exception {
    asignaPlan(clinicaA, "ventas");
    asignaPlan(clinicaB, "ventas");
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());
    aplica(VET_B, clinicaB, 2, 1, "2026-01-10", null).andExpect(status().isCreated());

    como(UUID.randomUUID(), "recepcionista", clinicaA, get("/api/v1/tickets"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets.length()").value(1))
        .andExpect(jsonPath("$.data.tickets[0].total").value(150.0))
        .andExpect(jsonPath("$.data.tickets[0].mascotaId").value(1));
    como(UUID.randomUUID(), "recepcionista", clinicaB, get("/api/v1/tickets"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.tickets.length()").value(1))
        .andExpect(jsonPath("$.data.tickets[0].total").value(200.0))
        .andExpect(jsonPath("$.data.tickets[0].mascotaId").value(2));
  }

  @Test
  void el_cargo_de_vacuna_se_lista_como_pendiente_sin_cobrarlo() throws Exception {
    asignaPlan(clinicaA, "ventas", "inventario");
    productoControlado(clinicaA, 1, 10);
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());

    como(UUID.randomUUID(), "recepcionista", clinicaA, get("/api/v1/tickets/pendientes"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].estado").value("BORRADOR"))
        .andExpect(jsonPath("$.data[0].origen").value("VACUNA"))
        .andExpect(jsonPath("$.data[0].importe").value(150.0))
        .andExpect(jsonPath("$.data[0].mascotaId").value(1))
        .andExpect(jsonPath("$.data[0].propietarioId").value(1))
        .andExpect(jsonPath("$.data[0].conceptos.length()").value(1))
        .andExpect(jsonPath("$.data[0].conceptos[0].nombre").value("Vacuna"))
        .andExpect(jsonPath("$.data[0].conceptos[0].cantidad").value(1))
        .andExpect(jsonPath("$.data[0].conceptos[0].subtotal").value(150.0));

    assertThat(cuenta(clinicaA, "pago", "true")).isEqualTo("0");
    assertThat(cuenta(clinicaA, "movimiento_inventario", "true")).isEqualTo("0");
    assertThat(existencia(clinicaA, 1)).isEqualTo(10);
  }

  @Test
  void el_listado_de_pendientes_no_mezcla_clinicas() throws Exception {
    asignaPlan(clinicaA, "ventas");
    asignaPlan(clinicaB, "ventas");
    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null).andExpect(status().isCreated());
    aplica(VET_B, clinicaB, 2, 1, "2026-01-10", null).andExpect(status().isCreated());

    como(UUID.randomUUID(), "recepcionista", clinicaA, get("/api/v1/tickets/pendientes"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].importe").value(150.0))
        .andExpect(jsonPath("$.data[0].mascotaId").value(1));
    como(UUID.randomUUID(), "recepcionista", clinicaB, get("/api/v1/tickets/pendientes"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].importe").value(200.0))
        .andExpect(jsonPath("$.data[0].mascotaId").value(2));
  }

  @Test
  void si_el_cargo_no_se_puede_crear_la_aplicacion_se_revierte() throws Exception {
    asignaPlan(clinicaA, "ventas");
    ejecuta("UPDATE %s.concepto SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));

    aplica(VET_A, clinicaA, 1, 1, "2026-01-10", null)
        .andExpect(status().isUnprocessableEntity())
        .andExpect(jsonPath("$.success").value(false));

    assertThat(cuenta(clinicaA, "vacuna_aplicada", "true")).isEqualTo("0");
    assertThat(cuenta(clinicaA, "vacuna_aplicada_version", "true")).isEqualTo("0");
    assertThat(cuenta(clinicaA, "ticket", "true")).isEqualTo("0");
  }

  private ResultActions emite(UUID persona, ClinicaPrueba clinica, long ticket) throws Exception {
    return como(
        persona,
        "recepcionista",
        clinica,
        post("/api/v1/tickets/" + ticket + "/emitir"),
        "{\"recibido\":1000}");
  }

  private static long ticketId(ClinicaPrueba clinica) throws SQLException {
    return Long.parseLong(valor("SELECT id FROM " + clinica.esquema() + ".ticket"));
  }

  private static void asignaPlan(ClinicaPrueba clinica, String... funciones) throws SQLException {
    long plan =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Vacunas "
                    + UUID.randomUUID()
                    + "') RETURNING id"));
    for (String funcion : funciones) {
      ejecuta(
          "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES ("
              + plan
              + ", '"
              + funcion
              + "')");
    }
    ejecuta("UPDATE catalogo.clinica SET plan_id = " + plan + " WHERE id = " + clinica.id());
  }

  private static void productoControlado(ClinicaPrueba clinica, long conceptoId, int existencia)
      throws SQLException {
    ejecuta(
        "INSERT INTO %s.inventario_producto (concepto_id, unidad) VALUES (%d, 'pieza')"
            .formatted(clinica.esquema(), conceptoId));
    ejecuta(
        ("INSERT INTO %s.entrada_inventario"
                + " (concepto_id, cantidad_recibida, restante, registrada_por)"
                + " VALUES (%d, %d, %d, gen_random_uuid())")
            .formatted(clinica.esquema(), conceptoId, existencia, existencia));
  }

  private static int existencia(ClinicaPrueba clinica, long conceptoId) throws SQLException {
    return Integer.parseInt(
        valor(
            "SELECT COALESCE(SUM(restante), 0) FROM %s.entrada_inventario WHERE concepto_id = %d"
                .formatted(clinica.esquema(), conceptoId)));
  }

  private ResultActions como(
      UUID persona, String rol, ClinicaPrueba clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(persona.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private ResultActions como(
      UUID persona,
      String rol,
      ClinicaPrueba clinica,
      MockHttpServletRequestBuilder peticion,
      String cuerpo)
      throws Exception {
    return como(
        persona, rol, clinica, peticion.contentType(MediaType.APPLICATION_JSON).content(cuerpo));
  }

  private ResultActions aplica(
      UUID vet, ClinicaPrueba clinica, long mascota, long vacuna, String fecha, String proxima)
      throws Exception {
    return como(
        vet, "veterinario", clinica, post(APLICACIONES), cuerpo(mascota, vacuna, fecha, proxima));
  }

  private ResultActions corrige(UUID vet, long id, int base, String fecha, String proxima)
      throws Exception {
    return como(
        vet,
        "veterinario",
        clinicaA,
        put(APLICACIONES + "/" + id),
        correccion(1, 1, base, fecha, proxima));
  }

  private static long idDe(ResultActions respuesta) throws Exception {
    MvcResult resultado = respuesta.andExpect(status().isCreated()).andReturn();
    return ((Number) JsonPath.read(resultado.getResponse().getContentAsString(), "$.data.id"))
        .longValue();
  }

  private static String cuerpo(long mascota, long vacuna, String fecha, String proxima) {
    return "{\"mascotaId\":%d,\"vacunaId\":%d,\"fechaAplicacion\":\"%s\"%s}"
        .formatted(
            mascota, vacuna, fecha, proxima == null ? "" : ",\"proximaDosis\":\"" + proxima + "\"");
  }

  private static String correccion(
      long mascota, long vacuna, int versionBase, String fecha, String proxima) {
    return "{\"mascotaId\":%d,\"vacunaId\":%d,\"versionBase\":%d,\"fechaAplicacion\":\"%s\"%s}"
        .formatted(
            mascota,
            vacuna,
            versionBase,
            fecha,
            proxima == null ? "" : ",\"proximaDosis\":\"" + proxima + "\"");
  }

  private static void membresia(UUID persona, ClinicaPrueba clinica) throws SQLException {
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('%s', %d, 'veterinario')"
            .formatted(persona, clinica.id()));
  }

  private static ClinicaPrueba registraClinica(
      MigracionTenantRepository estados, MigradorTenant migrador, String nombre)
      throws SQLException {
    try (Connection conexion = conexion();
        PreparedStatement sentencia =
            conexion.prepareStatement(
                "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES (?, ?)"
                    + " RETURNING id, esquema")) {
      sentencia.setString(1, nombre);
      sentencia.setString(2, ZONA.getId());
      try (ResultSet resultado = sentencia.executeQuery()) {
        resultado.next();
        long id = resultado.getLong("id");
        String esquema = resultado.getString("esquema");
        estados.registrarPendiente(esquema);
        migrador.aplicar(esquema);
        return new ClinicaPrueba(id, esquema);
      }
    }
  }

  private static int estado(ResultActions respuesta) throws Exception {
    return respuesta.andReturn().getResponse().getStatus();
  }

  private static List<Integer> enParalelo(int hilos, Callable<Integer> trabajo) throws Exception {
    CountDownLatch salida = new CountDownLatch(1);
    try (ExecutorService pool = Executors.newFixedThreadPool(hilos)) {
      List<Future<Integer>> futuros = new ArrayList<>();
      for (int i = 0; i < hilos; i++) {
        futuros.add(
            pool.submit(
                () -> {
                  salida.await();
                  return trabajo.call();
                }));
      }
      salida.countDown();
      List<Integer> resultados = new ArrayList<>();
      for (Future<Integer> futuro : futuros) {
        resultados.add(futuro.get());
      }
      return resultados;
    }
  }

  private static String cuenta(ClinicaPrueba clinica, String tabla, String condicion)
      throws SQLException {
    return valor(
        "SELECT count(*) FROM %s.%s WHERE %s".formatted(clinica.esquema(), tabla, condicion));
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

  private static String valor(String sql) throws SQLException {
    try (Connection conexion = conexion();
        Statement sentencia = conexion.createStatement();
        ResultSet resultado = sentencia.executeQuery(sql)) {
      resultado.next();
      return resultado.getString(1);
    }
  }
}
