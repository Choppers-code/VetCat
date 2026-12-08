package com.vetcat.configuracion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.fail;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.configuracion.dto.DatosClinicaRequest;
import com.vetcat.configuracion.dto.DatosClinicaResponse;
import com.vetcat.configuracion.dto.LogoResponse;
import com.vetcat.configuracion.service.DatosClinicaService;
import com.vetcat.configuracion.service.LogoClinicaService;
import com.vetcat.plataforma.dto.BajaClinicaRequest;
import com.vetcat.plataforma.service.AdministracionDeClinicasService;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.LockSupport;
import java.util.function.Supplier;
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
 * Carreras entre la baja de una clínica y las rutas que editan sus datos o su logo (CON-001 y
 * CON-010): la baja es terminal y una escritura concurrente no la revierte.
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
class ConcurrenciaDeDatosDeClinicaTest {

  private static final UUID ACTOR = UUID.randomUUID();
  private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 1, 2, 3, 4};

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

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
  }

  @Autowired JdbcTemplate jdbc;
  @Autowired CatalogoFachada catalogo;
  @Autowired AdministracionDeClinicasService administracion;
  @Autowired DatosClinicaService datos;
  @Autowired LogoClinicaService logos;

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
    for (String tabla : List.of("auditoria_plataforma", "clinica")) {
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

  /** Crea una clínica con su esquema mínimo: la respuesta de la baja cuenta sus mascotas. */
  private long clinica(String nombre) {
    Long id =
        jdbc.queryForObject(
            "INSERT INTO catalogo.clinica (nombre, zona_horaria) VALUES (?, 'UTC') RETURNING id",
            Long.class,
            nombre);
    String esquema =
        jdbc.queryForObject("SELECT esquema FROM catalogo.clinica WHERE id = ?", String.class, id);
    jdbc.execute("CREATE SCHEMA " + esquema);
    jdbc.execute("CREATE TABLE " + esquema + ".mascota (activo boolean NOT NULL DEFAULT true)");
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

  private String direccion(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT direccion FROM catalogo.clinica WHERE id = ?", String.class, clinicaId);
  }

  private byte[] logo(long clinicaId) {
    return jdbc.queryForObject(
        "SELECT logo FROM catalogo.clinica WHERE id = ?", byte[].class, clinicaId);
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

  /**
   * La baja toma el bloqueo de la fila y, mientras lo conserva, la otra ruta intenta escribir.
   * Devuelve el futuro de la escritura para que cada prueba compruebe lo suyo.
   */
  private <T> Future<T> conUnaBajaBloqueada(long clinica, Supplier<T> escritura) throws Exception {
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

    Future<T> concurrente =
        hilos.submit(
            () -> {
              esperar(bajaBloqueada);
              return escritura.get();
            });

    esperarBloqueoDeFila();
    seguirBaja.countDown();
    baja.get(30, TimeUnit.SECONDS);
    return concurrente;
  }

  @Test
  void editarLosDatosConcurrenteConUnaBajaNoLaRevierte() throws Exception {
    long clinica = clinica("Carrera datos");

    Future<DatosClinicaResponse> edicion =
        conUnaBajaBloqueada(
            clinica,
            () ->
                datos.editar(
                    clinica,
                    new DatosClinicaRequest(
                        "Nombre editado",
                        "Calle 1",
                        "5511111111",
                        "hola@vetcat.dev",
                        "Lunes a viernes")));

    assertThat(edicion.get(30, TimeUnit.SECONDS).nombre()).isEqualTo("Nombre editado");
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(nombre(clinica)).isEqualTo("Nombre editado");
    assertThat(direccion(clinica)).isEqualTo("Calle 1");
  }

  @Test
  void guardarElLogoConcurrenteConUnaBajaNoLaRevierte() throws Exception {
    long clinica = clinica("Carrera logo");

    Future<LogoResponse> guardado =
        conUnaBajaBloqueada(clinica, () -> logos.guardar(clinica, "image/png", PNG));

    assertThat(guardado.get(30, TimeUnit.SECONDS).tipo()).isEqualTo("image/png");
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(logo(clinica)).isEqualTo(PNG);
  }

  @Test
  void quitarElLogoConcurrenteConUnaBajaNoLaRevierte() throws Exception {
    long clinica = clinica("Carrera logo quitado");
    jdbc.update(
        "UPDATE catalogo.clinica SET logo = ?, logo_tipo = 'image/png' WHERE id = ?", PNG, clinica);

    Future<?> quitado =
        conUnaBajaBloqueada(
            clinica,
            () -> {
              logos.quitar(clinica);
              return null;
            });

    quitado.get(30, TimeUnit.SECONDS);
    assertThat(estado(clinica)).isEqualTo("BAJA");
    assertThat(logo(clinica)).isNull();
  }
}
