package com.vetcat.planes;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.fail;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.planes.dto.PagoPlanRequest;
import com.vetcat.planes.dto.PlanAsignadoResponse;
import com.vetcat.planes.service.PagoPlanInvalidoException;
import com.vetcat.planes.service.PagoPlanService;
import com.vetcat.planes.service.PlanesService;
import com.vetcat.planes.service.SuspensionDeClinicasService;
import com.vetcat.plataforma.dto.BajaClinicaRequest;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AdministracionDeClinicasService;
import com.vetcat.plataforma.service.AuditoriaService;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.LockSupport;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Carreras entre las rutas que cambian el estado de una clínica (CLI-004, CLI-006, PLA-002, PLA-006
 * y PLA-007): la baja es terminal y ninguna transición concurrente la pisa.
 *
 * <p>Cada prueba abre dos transacciones reales contra PostgreSQL. Una conserva el bloqueo de la
 * fila de la clínica y la otra compite por ella; el orden se controla con latches y con {@code
 * pg_locks}, nunca con esperas fijas.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.tenant.paquetes=com.vetcat.tenancy.prueba,com.vetcat.citas.entity",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@Timeout(120)
class ConcurrenciaDeEstadosTest {

  private static final UUID ACTOR = UUID.randomUUID();

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static Long plan;
  private static Long planAlterno;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
  }

  @BeforeAll
  static void preparaElCatalogo() throws SQLException {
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
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      var rs =
          s.executeQuery(
              "INSERT INTO catalogo.plan (nombre) VALUES ('Plan concurrencia') RETURNING id");
      rs.next();
      plan = rs.getLong(1);
      rs =
          s.executeQuery("INSERT INTO catalogo.plan (nombre) VALUES ('Plan alterno') RETURNING id");
      rs.next();
      planAlterno = rs.getLong(1);
    }
  }

  @Autowired JdbcTemplate jdbc;
  @Autowired CatalogoFachada catalogo;
  @Autowired AdministracionDeClinicasService administracion;
  @Autowired PagoPlanService pagos;
  @Autowired PlanesService planes;
  @Autowired SuspensionDeClinicasService suspension;
  @Autowired AuditoriaService auditoria;

  @Autowired
  @Qualifier("catalogoTransactionManager")
  PlatformTransactionManager gestorDelCatalogo;

  private TransactionTemplate transaccion;
  private ExecutorService hilos;

  @BeforeEach
  void preparaCadaPrueba() {
    jdbc.execute(
        """
        DO $$
        DECLARE s text;
        BEGIN
          FOR s IN SELECT esquema FROM catalogo.clinica LOOP
            EXECUTE format('DROP SCHEMA IF EXISTS %I CASCADE', s);
          END LOOP;
        END $$;
        """);
    for (String tabla : List.of("auditoria_plataforma", "pago_plan", "clinica")) {
      jdbc.update("DELETE FROM catalogo." + tabla);
    }
    transaccion = new TransactionTemplate(gestorDelCatalogo);
    transaccion.setTimeout(30);
    hilos = Executors.newFixedThreadPool(2);
  }

  @AfterEach
  void cierraLosHilos() {
    if (hilos != null) {
      hilos.shutdownNow();
    }
  }

  /**
   * Crea una clínica con su esquema mínimo y, si se indica, un pago que vence en esa fecha. El
   * esquema hace falta porque la respuesta de la baja consulta el detalle de la clínica.
   */
  private long clinica(String nombre, String estado, LocalDate venceEl) {
    Long id =
        jdbc.queryForObject(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria, plan_id, estado)"
                + " VALUES (?, 'UTC', ?, ?) RETURNING id",
            Long.class,
            nombre,
            plan,
            estado);
    String esquema =
        jdbc.queryForObject("SELECT esquema FROM catalogo.clinica WHERE id = ?", String.class, id);
    jdbc.execute("CREATE SCHEMA " + esquema);
    jdbc.execute("CREATE TABLE " + esquema + ".mascota (activo boolean NOT NULL DEFAULT true)");
    if (venceEl != null) {
      jdbc.update(
          "INSERT INTO catalogo.pago_plan"
              + " (clinica_id, monto, periodo_desde, periodo_hasta, autor)"
              + " VALUES (?, 100.00, ?, ?, 'prueba')",
          id,
          venceEl.minusMonths(1),
          venceEl);
    }
    return id;
  }

  private String nombre(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT nombre FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  private String estado(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT estado FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  private int cantidadDePagos(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT count(*) FROM catalogo.pago_plan WHERE clinica_id = ?", Integer.class, clinicaId);
  }

  private boolean haySuspensionAuditada(long clinicaId) {
    return auditoria.ultimasDeClinica(clinicaId).stream()
        .anyMatch(
            fila ->
                fila.accion() == AccionDePlataforma.CAMBIO_ESTADO_CLINICA
                    && fila.detalle().contains("Suspensión automática"));
  }

  private static LocalDate hoy() {
    return LocalDate.now(ZoneOffset.UTC);
  }

  private static void esperar(CountDownLatch latch) {
    try {
      if (!latch.await(20, TimeUnit.SECONDS)) {
        throw new AssertionError("La otra tarea no llegó a tiempo");
      }
    } catch (InterruptedException excepcion) {
      Thread.currentThread().interrupt();
      throw new AssertionError("Interrumpida mientras esperaba", excepcion);
    }
  }

  /** Espera a que otra transacción quede esperando un bloqueo de fila (visible en pg_locks). */
  private void esperarBloqueoDeFila() {
    long fin = System.nanoTime() + TimeUnit.SECONDS.toNanos(20);
    while (System.nanoTime() < fin) {
      Integer esperando =
          jdbc.queryForObject(
              "SELECT count(*) FROM pg_locks WHERE NOT granted AND locktype = 'transactionid'",
              Integer.class);
      if (esperando != null && esperando > 0) {
        return;
      }
      LockSupport.parkNanos(TimeUnit.MILLISECONDS.toNanos(20));
    }
    fail("Ninguna transacción llegó a esperar el bloqueo de la fila de la clínica");
  }

  @Test
  void unaBajaConcurrenteConUnPagoDejaLaClinicaEnBaja() throws Exception {
    long clinica = clinica("Carrera pago", "SUSPENDIDA", null);
    String nombre = nombre(clinica);
    CountDownLatch bajaBloqueada = new CountDownLatch(1);
    CountDownLatch seguirBaja = new CountDownLatch(1);

    Future<?> baja =
        hilos.submit(
            () ->
                transaccion.executeWithoutResult(
                    estado -> {
                      catalogo.bloquearClinica(clinica);
                      bajaBloqueada.countDown();
                      esperar(seguirBaja);
                      administracion.darDeBaja(clinica, new BajaClinicaRequest(nombre), ACTOR);
                    }));

    Future<PagoPlanInvalidoException> pago =
        hilos.submit(
            () -> {
              esperar(bajaBloqueada);
              try {
                pagos.registrar(
                    clinica,
                    new PagoPlanRequest(new BigDecimal("100.00"), hoy(), hoy().plusDays(30)),
                    ACTOR);
                return null;
              } catch (PagoPlanInvalidoException error) {
                return error;
              }
            });

    esperarBloqueoDeFila();
    seguirBaja.countDown();

    baja.get(30, TimeUnit.SECONDS);
    assertThat(pago.get(30, TimeUnit.SECONDS))
        .isInstanceOf(PagoPlanInvalidoException.class)
        .hasMessageContaining("dada de baja");
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(cantidadDePagos(clinica)).isZero();
  }

  @Test
  void unaAsignacionConcurrenteNoRevierteUnaBaja() throws Exception {
    long clinica = clinica("Carrera asignación", "ACTIVA", null);
    String nombre = nombre(clinica);
    CountDownLatch bajaBloqueada = new CountDownLatch(1);
    CountDownLatch seguirBaja = new CountDownLatch(1);

    Future<?> baja =
        hilos.submit(
            () ->
                transaccion.executeWithoutResult(
                    estado -> {
                      catalogo.bloquearClinica(clinica);
                      bajaBloqueada.countDown();
                      esperar(seguirBaja);
                      administracion.darDeBaja(clinica, new BajaClinicaRequest(nombre), ACTOR);
                    }));

    Future<PlanAsignadoResponse> asignacion =
        hilos.submit(
            () -> {
              esperar(bajaBloqueada);
              return planes.asignar(clinica, planAlterno, ACTOR);
            });

    esperarBloqueoDeFila();
    seguirBaja.countDown();

    baja.get(30, TimeUnit.SECONDS);
    asignacion.get(30, TimeUnit.SECONDS);
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(
            jdbc.queryForObject(
                "SELECT plan_id FROM catalogo.clinica WHERE id = ?", Long.class, clinica))
        .isEqualTo(planAlterno);
  }

  @Test
  void unaSuspensionConcurrenteNoPisaUnaBaja() throws Exception {
    long clinica = clinica("Carrera suspensión", "ACTIVA", hoy().minusDays(5));
    String nombre = nombre(clinica);
    CountDownLatch bajaBloqueada = new CountDownLatch(1);
    CountDownLatch seguirBaja = new CountDownLatch(1);

    Future<?> baja =
        hilos.submit(
            () ->
                transaccion.executeWithoutResult(
                    estado -> {
                      catalogo.bloquearClinica(clinica);
                      bajaBloqueada.countDown();
                      esperar(seguirBaja);
                      administracion.darDeBaja(clinica, new BajaClinicaRequest(nombre), ACTOR);
                    }));

    Future<Integer> suspensionProgramada =
        hilos.submit(
            () -> {
              esperar(bajaBloqueada);
              return suspension.suspenderVencidas();
            });

    esperarBloqueoDeFila();
    seguirBaja.countDown();

    baja.get(30, TimeUnit.SECONDS);
    assertThat(suspensionProgramada.get(30, TimeUnit.SECONDS)).isZero();
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(haySuspensionAuditada(clinica)).isFalse();
  }

  @Test
  void unPagoConcurrenteNoQuedaSuspendidoDespues() throws Exception {
    long clinica = clinica("Carrera pago vigencia", "ACTIVA", hoy().minusDays(5));
    CountDownLatch pagoBloqueado = new CountDownLatch(1);
    CountDownLatch seguirPago = new CountDownLatch(1);

    Future<?> pago =
        hilos.submit(
            () ->
                transaccion.executeWithoutResult(
                    estado -> {
                      catalogo.bloquearClinica(clinica);
                      pagoBloqueado.countDown();
                      esperar(seguirPago);
                      pagos.registrar(
                          clinica,
                          new PagoPlanRequest(new BigDecimal("100.00"), hoy(), hoy().plusDays(30)),
                          ACTOR);
                    }));

    Future<Integer> suspensionProgramada =
        hilos.submit(
            () -> {
              esperar(pagoBloqueado);
              return suspension.suspenderVencidas();
            });

    esperarBloqueoDeFila();
    seguirPago.countDown();

    pago.get(30, TimeUnit.SECONDS);
    assertThat(suspensionProgramada.get(30, TimeUnit.SECONDS)).isZero();
    assertThat(estado(clinica)).isEqualTo("ACTIVA");
    assertThat(haySuspensionAuditada(clinica)).isFalse();
  }
}
