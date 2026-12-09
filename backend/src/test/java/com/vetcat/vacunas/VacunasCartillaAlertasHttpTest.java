package com.vetcat.vacunas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.expediente.service.AuditoriaClinicaFachada;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.notificaciones.service.AvisosFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.plataforma.repository.MigracionTenantRepository;
import com.vetcat.plataforma.service.MigradorTenant;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.security.TokenTenantService;
import com.vetcat.tenancy.TenantContext;
import com.vetcat.vacunas.dto.VacunaAlertaResponse;
import com.vetcat.vacunas.repository.VacunaAplicadaRepository;
import com.vetcat.vacunas.service.VacunasConsultasService;
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Cartilla clínica (VAC-005) y alertas de vacunas (VAC-007) con dos clínicas reales: roles, tenant,
 * auditoría de cada lectura, foto vigente sin versiones, agrupación, dosis vigente, bordes del
 * umbral y mascotas o propietarios inactivos.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class VacunasCartillaAlertasHttpTest {

  private static final String ALERTAS = "/api/v1/vacunas/alertas";
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID VET_A = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000001");
  private static final UUID ADMIN_A = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000002");
  private static final UUID VET_B = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000003");

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static HikariDataSource pool;
  private static ClinicaPrueba clinicaA;
  private static ClinicaPrueba clinicaB;

  private record ClinicaPrueba(long id, String esquema) {}

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired VacunaAplicadaRepository aplicaciones;
  @Autowired MascotaFachada mascotas;
  @Autowired PropietarioFachada propietarios;
  @Autowired CatalogoFachada catalogo;
  @Autowired AuditoriaClinicaFachada auditoria;
  @Autowired VerificadorDePlan planes;
  @Autowired AvisosFachada avisos;
  @Autowired PlatformTransactionManager tenantTransactionManager;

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
    clinicaA = registraClinica(estados, migrador, "Cartilla A");
    clinicaB = registraClinica(estados, migrador, "Cartilla B");
  }

  @AfterAll
  static void cierraPool() {
    if (pool != null) {
      pool.close();
    }
  }

  /**
   * En A: Ana (1, activa) con Luna (1), Michi (2) y Vieja (3, inactiva), y Baja (2, inactivo) con
   * Huérfana (4). Vacunas Rabia (1, perro), Felina (2, gata) y SinDosis (3, perro). En B: Beto (1)
   * con Nube (1) y SoloB (77).
   */
  @BeforeEach
  void preparaDosClinicas() throws SQLException {
    for (ClinicaPrueba clinica : List.of(clinicaA, clinicaB)) {
      ejecuta(
          ("TRUNCATE %1$s.auditoria, %1$s.vacuna_aplicada_version, %1$s.vacuna_aplicada,"
                  + " %1$s.vacuna_catalogo, %1$s.mascota, %1$s.propietario,"
                  + " %1$s.notificacion RESTART IDENTITY CASCADE")
              .formatted(clinica.esquema()));
      ejecuta("DELETE FROM catalogo.usuario_clinica WHERE clinica_id = " + clinica.id());
      ejecuta("UPDATE catalogo.clinica SET plan_id = NULL WHERE id = " + clinica.id());
    }
    membresia(VET_A, clinicaA);
    membresia(ADMIN_A, clinicaA);
    membresia(VET_B, clinicaB);

    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111'),"
                .formatted(clinicaA.esquema())
            + " ('Baja', '5522222222')");
    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 2".formatted(clinicaA.esquema()));
    ejecuta(
        ("INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'PERRO'),"
                + " (1, 'Michi', 'GATO'), (1, 'Vieja', 'PERRO'), (2, 'Huérfana', 'PERRO')")
            .formatted(clinicaA.esquema()));
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 3".formatted(clinicaA.esquema()));
    ejecuta(
        ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias) VALUES"
                + " ('Rabia', 'PERRO', 365), ('Felina', 'GATO', 180), ('SinDosis', 'PERRO', 30)")
            .formatted(clinicaA.esquema()));

    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Beto', '5533333333')"
            .formatted(clinicaB.esquema()));
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Nube', 'GATO')"
            .formatted(clinicaB.esquema()));
    ejecuta(
        ("INSERT INTO %1$s.mascota (id, propietario_id, nombre, especie)"
                + " OVERRIDING SYSTEM VALUE VALUES (77, 1, 'SoloB', 'GATO')")
            .formatted(clinicaB.esquema()));
    ejecuta(
        ("INSERT INTO %s.vacuna_catalogo (nombre, especie, intervalo_dias) VALUES"
                + " ('Rabia B', 'GATO', 365)")
            .formatted(clinicaB.esquema()));
  }

  @ParameterizedTest(name = "{0} no entra a la cartilla ni a las alertas")
  @ValueSource(strings = {"recepcionista", "cliente", "super_admin"})
  void los_roles_ajenos_no_entran(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, get(cartilla(1))).andExpect(status().isForbidden());
    como(UUID.randomUUID(), rol, clinicaA, get(ALERTAS)).andExpect(status().isForbidden());
    mockMvc.perform(get(cartilla(1))).andExpect(status().isUnauthorized());
    mockMvc.perform(get(ALERTAS)).andExpect(status().isUnauthorized());
  }

  @ParameterizedTest(name = "{0} entra a la cartilla y a las alertas")
  @ValueSource(strings = {"veterinario", "clinica_admin"})
  void el_personal_clinico_entra(String rol) throws Exception {
    como(UUID.randomUUID(), rol, clinicaA, get(cartilla(1))).andExpect(status().isOk());
    como(UUID.randomUUID(), rol, clinicaA, get(ALERTAS)).andExpect(status().isOk());
  }

  @Test
  void la_cartilla_trae_solo_la_foto_vigente_agrupada_por_vacuna_y_en_orden_inverso()
      throws Exception {
    long corregida =
        aplicacion(
            clinicaA,
            1,
            1,
            fecha("2025-01-10"),
            fecha("2026-01-10"),
            fecha("2026-01-10"),
            "L-1",
            1);
    version(clinicaA, corregida, 1, fecha("2025-01-10"), fecha("2026-01-10"));
    corrigeCabecera(clinicaA, corregida, fecha("2025-03-01"), fecha("2026-03-01"), "L-1b", 2);
    version(clinicaA, corregida, 2, fecha("2025-03-01"), fecha("2026-03-01"));
    aplicacion(
        clinicaA, 1, 1, fecha("2026-01-10"), fecha("2027-01-10"), fecha("2027-01-10"), "L-2", 1);
    aplicacion(
        clinicaA, 1, 2, fecha("2026-02-01"), fecha("2026-07-31"), fecha("2026-08-15"), "L-3", 1);

    como(VET_A, "veterinario", clinicaA, get(cartilla(1)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].id").isNumber())
        .andExpect(jsonPath("$.data[0].mascotaId").value(1))
        .andExpect(jsonPath("$.data[0].vacunaId").value(2))
        .andExpect(jsonPath("$.data[0].fechaAplicacion").value("2026-02-01"))
        .andExpect(jsonPath("$.data[0].veterinarioId").value(7))
        .andExpect(jsonPath("$.data[0].lote").value("L-3"))
        .andExpect(jsonPath("$.data[0].observaciones").value("nota"))
        .andExpect(jsonPath("$.data[0].proximaDosisCalculada").value("2026-07-31"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value("2026-08-15"))
        .andExpect(jsonPath("$.data[0].proximaDosisAjustada").value(true))
        .andExpect(jsonPath("$.data[0].version").value(1))
        .andExpect(jsonPath("$.data[1].vacunaId").value(1))
        .andExpect(jsonPath("$.data[1].fechaAplicacion").value("2026-01-10"))
        .andExpect(jsonPath("$.data[2].vacunaId").value(1))
        .andExpect(jsonPath("$.data[2].fechaAplicacion").value("2025-03-01"))
        .andExpect(jsonPath("$.data[2].version").value(2));
  }

  @Test
  void una_mascota_dada_de_baja_conserva_su_cartilla_y_la_ajena_o_inexistente_es_404()
      throws Exception {
    aplicacion(
        clinicaA, 3, 1, fecha("2025-06-01"), fecha("2026-06-01"), fecha("2026-06-01"), null, 1);

    como(VET_A, "veterinario", clinicaA, get(cartilla(3)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1));
    como(VET_A, "veterinario", clinicaA, get(cartilla(77))).andExpect(status().isNotFound());
    como(VET_A, "veterinario", clinicaA, get(cartilla(9999))).andExpect(status().isNotFound());
    como(VET_B, "veterinario", clinicaB, get(cartilla(77))).andExpect(status().isOk());

    assertThat(auditorias(clinicaA, "CARTILLA_LEIDA")).isEqualTo("1");
    assertThat(auditorias(clinicaB, "CARTILLA_LEIDA")).isEqualTo("1");
  }

  @Test
  void cada_lectura_clinica_se_audita_con_su_actor() throws Exception {
    como(VET_A, "veterinario", clinicaA, get(cartilla(1))).andExpect(status().isOk());
    como(VET_A, "veterinario", clinicaA, get(cartilla(1))).andExpect(status().isOk());
    como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());

    assertThat(auditorias(clinicaA, "CARTILLA_LEIDA")).isEqualTo("2");
    assertThat(auditorias(clinicaA, "ALERTAS_VACUNAS_LEIDAS")).isEqualTo("1");
    assertThat(
            valor(
                ("SELECT DISTINCT actor_keycloak_id || ':' || entidad || ':' || entidad_id"
                        + " FROM %s.auditoria WHERE accion = 'CARTILLA_LEIDA'")
                    .formatted(clinicaA.esquema())))
        .isEqualTo(VET_A + ":mascota:1");
    assertThat(
            valor(
                ("SELECT actor_keycloak_id || ':' || entidad || ':' || entidad_id"
                        + " FROM %s.auditoria WHERE accion = 'ALERTAS_VACUNAS_LEIDAS'")
                    .formatted(clinicaA.esquema())))
        .isEqualTo(VET_A + ":clinica:" + clinicaA.id());
  }

  @Test
  void las_alertas_usan_la_dosis_vigente_y_los_bordes_de_hoy_treinta_y_treinta_y_uno()
      throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    // Ayer: vencida.
    aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);
    // Hoy: próxima, cero días.
    aplicacion(clinicaA, 2, 2, hoy.minusDays(180), hoy, hoy, null, 1);
    // Treinta días: dentro.
    aplicacion(clinicaA, 1, 2, hoy.minusDays(150), hoy.plusDays(30), hoy.plusDays(30), null, 1);
    // Treinta y uno: fuera, y SinDosis nunca se aplicó.
    aplicacion(clinicaA, 2, 1, hoy.minusDays(334), hoy.plusDays(31), hoy.plusDays(31), null, 1);

    como(VET_A, "veterinario", clinicaA, get(ALERTAS))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].mascotaId").value(1))
        .andExpect(jsonPath("$.data[0].propietarioId").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data[0].propietarioNombre").value("Ana"))
        .andExpect(jsonPath("$.data[0].vacunaId").value(1))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Rabia"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value(hoy.minusDays(1).toString()))
        .andExpect(jsonPath("$.data[0].diasRestantes").value(-1))
        .andExpect(jsonPath("$.data[0].estado").value("VENCIDA"))
        .andExpect(jsonPath("$.data[1].mascotaNombre").value("Michi"))
        .andExpect(jsonPath("$.data[1].diasRestantes").value(0))
        .andExpect(jsonPath("$.data[1].estado").value("PROXIMA"))
        .andExpect(jsonPath("$.data[2].vacunaNombre").value("Felina"))
        .andExpect(jsonPath("$.data[2].diasRestantes").value(30))
        .andExpect(jsonPath("$.data[2].estado").value("PROXIMA"));
  }

  @Test
  void las_alertas_omiten_mascotas_y_propietarios_inactivos() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    aplicacion(clinicaA, 3, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);
    aplicacion(clinicaA, 4, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);
    aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);

    como(VET_A, "veterinario", clinicaA, get(ALERTAS))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Luna"));
  }

  @Test
  void una_dosis_nueva_reemplaza_a_la_anterior_en_la_lista() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    // Rabia: la vieja vencida ya no cuenta porque la nueva está lejos.
    aplicacion(clinicaA, 1, 1, hoy.minusDays(400), hoy.minusDays(35), hoy.minusDays(35), null, 1);
    aplicacion(clinicaA, 1, 1, hoy.minusDays(10), hoy.plusDays(355), hoy.plusDays(355), null, 1);
    // Felina: la vieja vencida se reemplaza por la nueva próxima.
    aplicacion(clinicaA, 2, 2, hoy.minusDays(300), hoy.minusDays(120), hoy.minusDays(120), null, 1);
    aplicacion(clinicaA, 2, 2, hoy.minusDays(10), hoy.plusDays(10), hoy.plusDays(10), null, 1);

    como(VET_A, "veterinario", clinicaA, get(ALERTAS))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].vacunaNombre").value("Felina"))
        .andExpect(jsonPath("$.data[0].proximaDosis").value(hoy.plusDays(10).toString()));
  }

  @Test
  void las_alertas_de_otra_clinica_no_se_mezclan() throws Exception {
    LocalDate hoy = LocalDate.now(ZONA);
    aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);
    aplicacion(clinicaB, 1, 1, hoy.minusDays(366), hoy.minusDays(1), hoy.minusDays(1), null, 1);

    como(VET_A, "veterinario", clinicaA, get(ALERTAS))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Luna"))
        .andExpect(jsonPath("$.data[0].propietarioNombre").value("Ana"));
    como(VET_B, "veterinario", clinicaB, get(ALERTAS))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].mascotaNombre").value("Nube"))
        .andExpect(jsonPath("$.data[0].propietarioNombre").value("Beto"));
  }

  @Test
  void el_umbral_de_alerta_viene_de_configuracion_y_no_de_una_constante() throws Exception {
    LocalDate referencia = LocalDate.of(2026, 12, 5);
    // A cinco días entra; a seis, no.
    aplicacion(
        clinicaA,
        1,
        1,
        referencia.minusDays(365),
        referencia.plusDays(5),
        referencia.plusDays(5),
        null,
        1);
    aplicacion(
        clinicaA,
        2,
        2,
        referencia.minusDays(180),
        referencia.plusDays(6),
        referencia.plusDays(6),
        null,
        1);

    List<VacunaAlertaResponse> conCinco =
        TenantContext.ejecutar(
            clinicaA.id(),
            () ->
                new TransactionTemplate(tenantTransactionManager)
                    .execute(
                        estado ->
                            new VacunasConsultasService(
                                    aplicaciones,
                                    mascotas,
                                    propietarios,
                                    catalogo,
                                    auditoria,
                                    planes,
                                    avisos,
                                    new VacunasProperties(5),
                                    Clock.fixed(referencia.atStartOfDay(ZONA).toInstant(), ZONA))
                                .alertas(VET_A)));

    assertThat(conCinco).extracting(VacunaAlertaResponse::vacunaNombre).containsExactly("Rabia");
  }

  /**
   * NOT-007: la consulta de alertas deja el recordatorio en la bandeja del cliente vinculado, una
   * vez por dosis, solo con la función de plan y solo en la clínica del token.
   */
  @Nested
  class RecordatoriosDeVacunas {

    private static final UUID CLIENTE_A = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000004");
    private static final UUID CLIENTE_B = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000005");

    @BeforeEach
    void vinculaClientes() throws SQLException {
      membresia(CLIENTE_A, clinicaA, "cliente");
      membresia(CLIENTE_B, clinicaB, "cliente");
      vincula(clinicaA, 1, CLIENTE_A);
      vincula(clinicaB, 1, CLIENTE_B);
    }

    @Test
    void el_aviso_llega_solo_al_cliente_de_la_clinica_que_lo_genera() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      asignaPlan(clinicaB, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);
      aplicacion(clinicaB, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);

      como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());

      assertThat(avisosEn(clinicaA, CLIENTE_A)).isEqualTo(1);
      assertThat(avisosEn(clinicaB, CLIENTE_B)).isZero();

      como(VET_B, "veterinario", clinicaB, get(ALERTAS)).andExpect(status().isOk());

      assertThat(avisosEn(clinicaB, CLIENTE_B)).isEqualTo(1);
      assertThat(avisosEn(clinicaA, CLIENTE_A)).isEqualTo(1);
    }

    @Test
    void sin_la_funcion_recordatorios_no_se_crea_el_aviso() throws Exception {
      asignaPlan(clinicaB, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);
      aplicacion(clinicaB, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);

      como(VET_A, "veterinario", clinicaA, get(ALERTAS))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.length()").value(1));
      assertThat(avisosEn(clinicaA, CLIENTE_A)).isZero();

      como(VET_B, "veterinario", clinicaB, get(ALERTAS)).andExpect(status().isOk());
      assertThat(avisosEn(clinicaB, CLIENTE_B)).isEqualTo(1);
    }

    @Test
    void consultar_dos_veces_no_duplica_el_mismo_recordatorio() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);

      for (int vez = 0; vez < 2; vez++) {
        como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());
      }

      assertThat(avisosEn(clinicaA, CLIENTE_A)).isEqualTo(1);
    }

    @Test
    void fuera_de_siete_dias_sigue_en_alertas_pero_no_en_la_bandeja() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(360), hoy.plusDays(10), hoy.plusDays(10), null, 1);

      como(VET_A, "veterinario", clinicaA, get(ALERTAS))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.length()").value(1));
      assertThat(avisosEn(clinicaA, CLIENTE_A)).isZero();
    }

    @Test
    void sin_cuenta_vinculada_no_hay_aviso_pero_la_alerta_sigue() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      ejecuta(
          "DELETE FROM %s.vinculacion_portal WHERE propietario_id = 1"
              .formatted(clinicaA.esquema()));
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);

      como(VET_A, "veterinario", clinicaA, get(ALERTAS))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.length()").value(1));
      assertThat(avisosEn(clinicaA, CLIENTE_A)).isZero();
    }

    @Test
    void el_aviso_aparece_en_la_bandeja_del_cliente_y_se_marca_leido() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);
      como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());

      String token = tokenDe(CLIENTE_A, "cliente", clinicaA);
      mockMvc
          .perform(get("/api/v1/notificaciones").header("Authorization", "Bearer " + token))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones.length()").value(1))
          .andExpect(jsonPath("$.data.notificaciones[0].tipo").value("VACUNA"))
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("Recordatorio de vacuna"))
          .andExpect(
              jsonPath("$.data.notificaciones[0].texto")
                  .value("Tu mascota tiene una próxima dosis de vacuna pendiente."))
          .andExpect(jsonPath("$.data.notificaciones[0].referenciaTipo").value("mascota"))
          .andExpect(jsonPath("$.data.notificaciones[0].referenciaId").value(1))
          .andExpect(jsonPath("$.data.notificaciones[0].leida").value(false));

      long aviso =
          Long.parseLong(
              valor(
                  "SELECT id FROM %s.notificacion WHERE usuario_keycloak_id = '%s'"
                      .formatted(clinicaA.esquema(), CLIENTE_A)));
      mockMvc
          .perform(
              put("/api/v1/notificaciones/" + aviso + "/leida")
                  .header("Authorization", "Bearer " + token))
          .andExpect(status().isOk());
      mockMvc
          .perform(
              get("/api/v1/notificaciones/contador").header("Authorization", "Bearer " + token))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.noLeidas").value(0));
    }

    @Test
    void una_dosis_nueva_genera_un_aviso_nuevo() throws Exception {
      asignaPlan(clinicaA, planConRecordatorios());
      LocalDate hoy = LocalDate.now(ZONA);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(366), hoy.plusDays(3), hoy.plusDays(3), null, 1);
      como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());
      aplicacion(clinicaA, 1, 1, hoy.minusDays(10), hoy.plusDays(355), hoy.plusDays(355), null, 1);
      aplicacion(clinicaA, 1, 1, hoy.minusDays(1), hoy.plusDays(2), hoy.plusDays(2), null, 1);

      como(VET_A, "veterinario", clinicaA, get(ALERTAS)).andExpect(status().isOk());

      assertThat(avisosEn(clinicaA, CLIENTE_A)).isEqualTo(2);
    }
  }

  // ---------- Ayudas ----------

  private static String cartilla(long mascota) {
    return "/api/v1/mascotas/" + mascota + "/vacunas";
  }

  private ResultActions como(
      UUID persona, String rol, ClinicaPrueba clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(persona.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private static LocalDate fecha(String fecha) {
    return LocalDate.parse(fecha);
  }

  /** Aplicación vigente; el intervalo sale de la fecha calculada y el ajuste se deduce. */
  private static long aplicacion(
      ClinicaPrueba clinica,
      long mascota,
      long vacuna,
      LocalDate fecha,
      LocalDate calculada,
      LocalDate proxima,
      String lote,
      int version)
      throws SQLException {
    int intervalo = (int) ChronoUnit.DAYS.between(fecha, calculada);
    return Long.parseLong(
        valor(
            ("INSERT INTO %s.vacuna_aplicada (mascota_id, vacuna_id, fecha_aplicacion,"
                    + " proxima_dosis_calculada, proxima_dosis, proxima_dosis_ajustada, lote,"
                    + " observaciones, veterinario_id, intervalo_dias, version, actualizada_en)"
                    + " VALUES (%d, %d, '%s', '%s', '%s', %s, %s, 'nota', 7, %d, %d, now())"
                    + " RETURNING id")
                .formatted(
                    clinica.esquema(),
                    mascota,
                    vacuna,
                    fecha,
                    calculada,
                    proxima,
                    !proxima.equals(calculada),
                    lote == null ? "NULL" : "'" + lote + "'",
                    intervalo,
                    version)));
  }

  /** Foto inmutable de una versión anterior de la aplicación. */
  private static void version(
      ClinicaPrueba clinica, long aplicacion, int numero, LocalDate fecha, LocalDate proxima)
      throws SQLException {
    int intervalo = (int) ChronoUnit.DAYS.between(fecha, proxima);
    ejecuta(
        ("INSERT INTO %s.vacuna_aplicada_version (vacuna_aplicada_id, numero, fecha_aplicacion,"
                + " proxima_dosis_calculada, proxima_dosis, proxima_dosis_ajustada, intervalo_dias,"
                + " veterinario_id, autor_keycloak_id) VALUES (%d, %d, '%s', '%s', '%s', false,"
                + " %d, 7, '%s')")
            .formatted(
                clinica.esquema(),
                aplicacion,
                numero,
                fecha,
                proxima,
                proxima,
                intervalo,
                UUID.randomUUID()));
  }

  /** La cabecera queda en la foto nueva; las versiones anteriores siguen en su tabla. */
  private static void corrigeCabecera(
      ClinicaPrueba clinica,
      long aplicacion,
      LocalDate fecha,
      LocalDate proxima,
      String lote,
      int version)
      throws SQLException {
    ejecuta(
        ("UPDATE %s.vacuna_aplicada SET fecha_aplicacion = '%s', proxima_dosis_calculada = '%s',"
                + " proxima_dosis = '%s', lote = '%s', version = %d WHERE id = %d")
            .formatted(clinica.esquema(), fecha, proxima, proxima, lote, version, aplicacion));
  }

  private static String auditorias(ClinicaPrueba clinica, String accion) throws SQLException {
    return valor(
        "SELECT count(*) FROM %s.auditoria WHERE accion = '%s'"
            .formatted(clinica.esquema(), accion));
  }

  private static void membresia(UUID persona, ClinicaPrueba clinica) throws SQLException {
    membresia(persona, clinica, "veterinario");
  }

  private static void membresia(UUID persona, ClinicaPrueba clinica, String rol)
      throws SQLException {
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('%s', %d, '%s')"
            .formatted(persona, clinica.id(), rol));
  }

  /** Cuenta del portal vinculada al propietario indicado de la clínica. */
  private static void vincula(ClinicaPrueba clinica, long propietario, UUID cliente)
      throws SQLException {
    ejecuta(
        "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (%d, '%s')"
            .formatted(clinica.esquema(), propietario, cliente));
  }

  private static long planConRecordatorios() throws SQLException {
    long plan =
        Long.parseLong(
            valor(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Recordatorios %s') RETURNING id"
                    .formatted(UUID.randomUUID())));
    ejecuta(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (%d, 'recordatorios')"
            .formatted(plan));
    return plan;
  }

  private static void asignaPlan(ClinicaPrueba clinica, long plan) throws SQLException {
    ejecuta("UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d".formatted(plan, clinica.id()));
  }

  private static long avisosEn(ClinicaPrueba clinica, UUID usuario) throws SQLException {
    return Long.parseLong(
        valor(
            "SELECT count(*) FROM %s.notificacion WHERE usuario_keycloak_id = '%s'"
                .formatted(clinica.esquema(), usuario)));
  }

  private String tokenDe(UUID persona, String rol, ClinicaPrueba clinica) {
    return tokens.emitir(persona.toString(), clinica.id(), List.of(rol));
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
