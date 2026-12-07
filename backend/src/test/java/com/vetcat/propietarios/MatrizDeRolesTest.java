package com.vetcat.propietarios;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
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
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Matriz de roles del módulo de propietarios y mascotas, con datos reales (#170).
 *
 * <p>Cada operación se prueba con los cinco roles y sin token. Si se quita un {@code @PreAuthorize}
 * de clase o de método, algún rol que debía recibir 403 entra y la prueba falla. Además, cada
 * endpoint de los dos módulos tiene que estar en la matriz: uno nuevo sin fila hace fallar {@link
 * #todo_endpoint_del_modulo_esta_en_la_matriz()}.
 */
@Testcontainers
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class MatrizDeRolesTest {

  private static final List<String> ROLES =
      List.of("clinica_admin", "recepcionista", "veterinario", "cliente", "super_admin");
  private static final Set<String> PERSONAL =
      Set.of("clinica_admin", "recepcionista", "veterinario");
  private static final Set<String> ADMIN = Set.of("clinica_admin");

  /**
   * Una fila de la matriz.
   *
   * @param patron método y ruta tal como los declara el controlador
   * @param metodo método HTTP de la petición
   * @param ruta ruta concreta, sobre el propietario 1 o la mascota 1
   * @param cuerpo JSON de la petición, o {@code null}
   * @param permitidos roles que pasan; los demás reciben 403
   */
  record Operacion(
      String patron, String metodo, String ruta, String cuerpo, Set<String> permitidos) {

    MockHttpServletRequestBuilder peticion() {
      MockHttpServletRequestBuilder peticion =
          switch (metodo) {
            case "GET" -> get(ruta);
            case "POST" -> post(ruta);
            case "PUT" -> put(ruta);
            default -> throw new IllegalArgumentException(metodo);
          };
      return cuerpo == null
          ? peticion
          : peticion.contentType(MediaType.APPLICATION_JSON).content(cuerpo);
    }

    @Override
    public String toString() {
      return metodo + " " + ruta;
    }
  }

  private static final String PROPIETARIOS = "/api/v1/propietarios";
  private static final String MASCOTAS = "/api/v1/mascotas";
  private static final String BUSQUEDA = "/api/v1/busqueda";

  private static final List<Operacion> MATRIZ =
      List.of(
          new Operacion(
              "POST " + PROPIETARIOS,
              "POST",
              PROPIETARIOS,
              """
              {"nombre": "Beto", "telefono": "5522222222"}""",
              PERSONAL),
          new Operacion(
              "GET " + PROPIETARIOS + "/{id}", "GET", PROPIETARIOS + "/1", null, PERSONAL),
          new Operacion(
              "PUT " + PROPIETARIOS + "/{id}",
              "PUT",
              PROPIETARIOS + "/1",
              """
              {"nombre": "Ana López", "telefono": "5511111111"}""",
              PERSONAL),
          new Operacion(
              "POST " + PROPIETARIOS + "/{id}/baja", "POST", PROPIETARIOS + "/1/baja", null, ADMIN),
          new Operacion(
              "POST " + PROPIETARIOS + "/{id}/reactivar",
              "POST",
              PROPIETARIOS + "/1/reactivar",
              null,
              ADMIN),
          new Operacion(
              "POST " + MASCOTAS,
              "POST",
              MASCOTAS,
              """
              {"propietarioId": 1, "nombre": "Sol", "especie": "GATO"}""",
              PERSONAL),
          new Operacion("GET " + MASCOTAS + "/{id}", "GET", MASCOTAS + "/1", null, PERSONAL),
          new Operacion(
              "PUT " + MASCOTAS + "/{id}",
              "PUT",
              MASCOTAS + "/1",
              """
              {"nombre": "Lunita", "especie": "GATO"}""",
              PERSONAL),
          new Operacion(
              "POST " + MASCOTAS + "/{id}/baja", "POST", MASCOTAS + "/1/baja", null, ADMIN),
          new Operacion(
              "POST " + MASCOTAS + "/{id}/reactivar",
              "POST",
              MASCOTAS + "/1/reactivar",
              null,
              ADMIN),
          new Operacion("GET " + BUSQUEDA, "GET", BUSQUEDA + "?q=ana", null, PERSONAL),
          new Operacion(
              "GET " + BUSQUEDA, "GET", BUSQUEDA + "?q=ana&incluirInactivos=true", null, ADMIN));

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  /** Las pruebas no dependen de Keycloak. */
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
    ejecuta("CREATE SCHEMA catalogo");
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
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  @Autowired
  @Qualifier("requestMappingHandlerMapping")
  RequestMappingHandlerMapping rutas;

  /**
   * La clínica empieza con el propietario 1 (Ana) y sus mascotas 1 y 2, todo activo y sin plan,
   * para que ningún límite ni función del plan se mezcle con la autorización.
   */
  @BeforeEach
  void preparaLaClinica() throws SQLException {
    if (clinica == null) {
      clinica =
          aprovisionamiento.aprovisionar(
              new AltaClinicaRequest(
                  "Clínica A", "a@vetcat.dev", null, "America/Mexico_City", "Ana", "a@vetcat.dev"));
    }
    ejecuta(
        """
        TRUNCATE %1$s.mascota, %1$s.propietario RESTART IDENTITY CASCADE;
        INSERT INTO %1$s.propietario (nombre, telefono) VALUES ('Ana', '5511111111');
        INSERT INTO %1$s.mascota (propietario_id, nombre, especie)
            VALUES (1, 'Luna', 'GATO'), (1, 'Max', 'PERRO');
        UPDATE catalogo.clinica SET plan_id = NULL WHERE id = %2$d
        """
            .formatted(clinica.esquema(), clinica.id()));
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
    String token = tokens.emitir("usuario-1", clinica.id(), List.of(rol));

    var respuesta =
        mockMvc.perform(operacion.peticion().header("Authorization", "Bearer " + token));

    if (operacion.permitidos().contains(rol)) {
      respuesta.andExpect(status().is2xxSuccessful()).andExpect(jsonPath("$.success").value(true));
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
        .perform(operacion.peticion())
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.data").doesNotExist());

    assertThat(foto()).isEqualTo(antes);
  }

  /** Un endpoint nuevo en estos módulos sin fila en la matriz no pasa sin que alguien lo decida. */
  @Test
  void todo_endpoint_del_modulo_esta_en_la_matriz() {
    Set<String> declarados = new TreeSet<>();
    rutas
        .getHandlerMethods()
        .forEach(
            (info, metodo) -> {
              String paquete = metodo.getBeanType().getPackageName();
              if (paquete.startsWith("com.vetcat.propietarios")
                  || paquete.startsWith("com.vetcat.mascotas")) {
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

  /** Propietarios y mascotas de la clínica, con todo lo que una petición podría cambiar. */
  private static String foto() throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs =
            s.executeQuery(
                """
                SELECT (SELECT string_agg(id || nombre || telefono || activo, '|' ORDER BY id)
                          FROM %1$s.propietario)
                    || ' / '
                    || (SELECT string_agg(id || nombre || especie || activo, '|' ORDER BY id)
                          FROM %1$s.mascota)
                """
                    .formatted(clinica.esquema()))) {
      rs.next();
      return rs.getString(1);
    }
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }
}
