package com.vetcat.configuracion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AdministradorNoDisponibleException;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.plataforma.service.RegistroDePersonal;
import com.vetcat.security.TokenTenantService;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicBoolean;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Personal de la clínica por HTTP (CON-002 a CON-004) con dos clínicas reales: aislamiento,
 * autorización por rol y el último administrador, también con peticiones simultáneas.
 */
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac",
      "vetcat.identidad.emisor=http://keycloak-de-prueba/realms/vetcat",
      "vetcat.identidad.jwk-set-uri=http://127.0.0.1:1/certs"
    })
@AutoConfigureMockMvc
class PersonalClinicaHttpTest {

  private static final String RUTA = "/api/v1/clinica/personal";

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  /** Las pruebas no dependen de Keycloak: id estable por correo y fallo conmutable. */
  @TestConfiguration
  static class KeycloakDePrueba {
    static final Map<String, UUID> IDS = new ConcurrentHashMap<>();
    static final AtomicBoolean FALLA = new AtomicBoolean();

    static UUID idDe(String correo) {
      return IDS.computeIfAbsent(
          correo, c -> UUID.nameUUIDFromBytes(c.getBytes(StandardCharsets.UTF_8)));
    }

    static void reinicia() {
      IDS.clear();
      FALLA.set(false);
    }

    @Bean
    @Primary
    RegistroAdministrador registroAdministrador() {
      return (clinicaId, nombre, correo) -> UUID.randomUUID();
    }

    @Bean
    @Primary
    RegistroDePersonal registroDePersonal() {
      return (clinicaId, nombre, correo, roles) -> {
        if (FALLA.get()) {
          throw new AdministradorNoDisponibleException();
        }
        return idDe(correo);
      };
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

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;

  private static final UUID ADMIN_1 = UUID.randomUUID();
  private static final UUID ADMIN_2 = UUID.randomUUID();
  private static final UUID VETERINARIA = UUID.randomUUID();
  private static final UUID ADMIN_DE_B = UUID.randomUUID();
  private static final UUID NUEVA = UUID.randomUUID();
  private static final String CORREO_NUEVA = "nueva@vetcat.dev";

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  /**
   * La clínica A tiene dos administradores y una veterinaria; la B, un administrador. Todos
   * activos.
   */
  @BeforeEach
  void preparaDosClinicas() throws SQLException {
    KeycloakDePrueba.reinicia();
    KeycloakDePrueba.IDS.put(CORREO_NUEVA, NUEVA);
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
    }
    ejecuta(
        "DELETE FROM catalogo.usuario_clinica WHERE clinica_id IN (%d, %d)"
            .formatted(clinicaA.id(), clinicaB.id()));
    fila(ADMIN_1, clinicaA, "clinica_admin");
    fila(ADMIN_2, clinicaA, "clinica_admin");
    fila(VETERINARIA, clinicaA, "veterinario");
    fila(ADMIN_DE_B, clinicaB, "clinica_admin");
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  private static void fila(UUID persona, ClinicaResponse clinica, String rol) throws SQLException {
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('%s', %d, '%s')"
            .formatted(persona, clinica.id(), rol));
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  /** Roles y estado de una persona en una clínica, por ejemplo {@code clinica_admin:ACTIVO}. */
  private static String filas(UUID persona, ClinicaResponse clinica) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs =
            s.executeQuery(
                "SELECT coalesce(string_agg(rol || ':' || estado, ',' ORDER BY rol), '')"
                    + " FROM catalogo.usuario_clinica WHERE keycloak_id = '%s' AND clinica_id = %d"
                        .formatted(persona, clinica.id()))) {
      rs.next();
      return rs.getString(1);
    }
  }

  private ResultActions como(
      UUID persona, String rol, ClinicaResponse clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(persona.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private ResultActions admin(MockHttpServletRequestBuilder peticion) throws Exception {
    return como(ADMIN_1, "clinica_admin", clinicaA, peticion);
  }

  private static MockHttpServletRequestBuilder conCuerpo(
      MockHttpServletRequestBuilder peticion, String cuerpo) {
    return peticion.contentType(MediaType.APPLICATION_JSON).content(cuerpo);
  }

  @Test
  void lista_solo_el_personal_de_la_clinica_del_token() throws Exception {
    admin(get(RUTA))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.success").value(true))
        .andExpect(jsonPath("$.data.length()").value(3));

    como(ADMIN_DE_B, "clinica_admin", clinicaB, get(RUTA))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].keycloakId").value(ADMIN_DE_B.toString()));
  }

  @Test
  void da_de_alta_por_correo_solo_en_la_clinica_del_token_y_es_idempotente() throws Exception {
    String cuerpo =
        """
        {"correo": "%s", "nombre": "Dra. Nueva", "roles": ["recepcionista"]}"""
            .formatted(CORREO_NUEVA);

    admin(conCuerpo(post(RUTA), cuerpo))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.roles[0]").value("recepcionista"))
        .andExpect(jsonPath("$.data.estado").value("ACTIVO"))
        .andExpect(jsonPath("$.data.nombre").value("Dra. Nueva"));
    assertThat(filas(NUEVA, clinicaA)).isEqualTo("recepcionista:ACTIVO");
    assertThat(filas(NUEVA, clinicaB)).as("la otra clínica no cambia").isEmpty();

    admin(
            conCuerpo(
                post(RUTA),
                """
                {"correo": "%s", "nombre": "Dra. Reciente",
                 "roles": ["veterinario", "recepcionista"]}"""
                    .formatted(CORREO_NUEVA)))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.roles.length()").value(2))
        .andExpect(jsonPath("$.data.nombre").value("Dra. Reciente"));
    assertThat(filas(NUEVA, clinicaA)).isEqualTo("recepcionista:ACTIVO,veterinario:ACTIVO");
  }

  @Test
  void reutiliza_la_cuenta_que_ya_existe_y_la_anade_a_otra_clinica() throws Exception {
    UUID existente = UUID.randomUUID();
    KeycloakDePrueba.IDS.put("compartida@vetcat.dev", existente);
    fila(existente, clinicaB, "recepcionista");

    admin(
            conCuerpo(
                post(RUTA),
                """
                {"correo": "compartida@vetcat.dev", "nombre": "Compartida",
                 "roles": ["veterinario"]}"""))
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.keycloakId").value(existente.toString()));

    assertThat(filas(existente, clinicaA)).isEqualTo("veterinario:ACTIVO");
    assertThat(filas(existente, clinicaB)).isEqualTo("recepcionista:ACTIVO");
  }

  @Test
  void si_keycloak_no_responde_responde_503_y_no_crea_pertenencia() throws Exception {
    KeycloakDePrueba.FALLA.set(true);

    admin(
            conCuerpo(
                post(RUTA),
                """
                {"correo": "sin-keycloak@vetcat.dev", "nombre": "Sin Keycloak",
                 "roles": ["veterinario"]}"""))
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(
            jsonPath("$.message")
                .value("El alta de personal no está disponible: Keycloak no respondió"));

    UUID id = UUID.nameUUIDFromBytes("sin-keycloak@vetcat.dev".getBytes(StandardCharsets.UTF_8));
    assertThat(filas(id, clinicaA)).isEmpty();
  }

  @Test
  void el_alta_no_deja_a_la_clinica_sin_administrador() throws Exception {
    fila(ADMIN_DE_B, clinicaB, "veterinario");
    KeycloakDePrueba.IDS.put("admin-b@vetcat.dev", ADMIN_DE_B);

    como(
            ADMIN_DE_B,
            "clinica_admin",
            clinicaB,
            conCuerpo(
                post(RUTA),
                """
                {"correo": "admin-b@vetcat.dev", "nombre": "Admin B",
                 "roles": ["veterinario"]}"""))
        .andExpect(status().isConflict());

    assertThat(filas(ADMIN_DE_B, clinicaB)).isEqualTo("clinica_admin:ACTIVO,veterinario:ACTIVO");
  }

  @Test
  void rechaza_roles_que_no_son_de_personal_y_los_vacios() throws Exception {
    for (String roles : List.of("[\"cliente\"]", "[\"super_admin\"]")) {
      admin(
              conCuerpo(
                  post(RUTA),
                  "{\"correo\": \"%s\", \"nombre\": \"Nueva\", \"roles\": %s}"
                      .formatted(CORREO_NUEVA, roles)))
          .andExpect(status().is(422))
          .andExpect(jsonPath("$.success").value(false));
    }
    admin(
            conCuerpo(
                post(RUTA),
                "{\"correo\": \"%s\", \"nombre\": \"Nueva\", \"roles\": []}"
                    .formatted(CORREO_NUEVA)))
        .andExpect(status().is(422));
    admin(
            conCuerpo(
                post(RUTA),
                "{\"correo\": \"no-es-correo\", \"nombre\": \"Nueva\","
                    + " \"roles\": [\"veterinario\"]}"))
        .andExpect(status().is(422));
    assertThat(filas(NUEVA, clinicaA)).isEmpty();
  }

  @Test
  void cambia_los_roles_de_un_miembro_y_no_toca_a_los_de_otra_clinica() throws Exception {
    como(
            ADMIN_1,
            "clinica_admin",
            clinicaA,
            conCuerpo(
                put(RUTA + "/" + VETERINARIA + "/roles"),
                "{\"roles\": [\"recepcionista\", \"veterinario\"],"
                    + " \"nombre\": \"Dra. Nueva\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.roles.length()").value(2))
        .andExpect(jsonPath("$.data.nombre").value("Dra. Nueva"));
    assertThat(filas(VETERINARIA, clinicaA)).isEqualTo("recepcionista:ACTIVO,veterinario:ACTIVO");

    // Un identificador de la clínica B no existe para la A.
    admin(conCuerpo(put(RUTA + "/" + ADMIN_DE_B + "/roles"), "{\"roles\": [\"veterinario\"]}"))
        .andExpect(status().isNotFound());
    admin(post(RUTA + "/" + ADMIN_DE_B + "/desactivar")).andExpect(status().isNotFound());
    assertThat(filas(ADMIN_DE_B, clinicaB)).isEqualTo("clinica_admin:ACTIVO");
  }

  @Test
  void un_administrador_no_se_asigna_roles_que_no_tiene() throws Exception {
    admin(
            conCuerpo(
                put(RUTA + "/" + ADMIN_1 + "/roles"),
                "{\"roles\": [\"clinica_admin\", \"veterinario\"]}"))
        .andExpect(status().isForbidden());
    assertThat(filas(ADMIN_1, clinicaA)).isEqualTo("clinica_admin:ACTIVO");
  }

  @Test
  void desactiva_y_reactiva_sin_borrar_y_conserva_al_ultimo_administrador() throws Exception {
    admin(post(RUTA + "/" + VETERINARIA + "/desactivar"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("INACTIVO"));
    assertThat(filas(VETERINARIA, clinicaA)).isEqualTo("veterinario:INACTIVO");

    admin(post(RUTA + "/" + VETERINARIA + "/reactivar"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("ACTIVO"));

    admin(post(RUTA + "/" + ADMIN_2 + "/desactivar")).andExpect(status().isOk());
    admin(post(RUTA + "/" + ADMIN_1 + "/desactivar"))
        .andExpect(status().isConflict())
        .andExpect(
            jsonPath("$.message")
                .value("La clínica debe conservar al menos un administrador activo"));
    assertThat(filas(ADMIN_1, clinicaA)).isEqualTo("clinica_admin:ACTIVO");

    // Quitarse el último rol de administrador, conservando otro, también se rechaza.
    fila(ADMIN_1, clinicaA, "veterinario");
    admin(conCuerpo(put(RUTA + "/" + ADMIN_1 + "/roles"), "{\"roles\": [\"veterinario\"]}"))
        .andExpect(status().isConflict());
    assertThat(filas(ADMIN_1, clinicaA)).isEqualTo("clinica_admin:ACTIVO,veterinario:ACTIVO");
  }

  @Test
  void dos_administradores_que_se_desactivan_a_la_vez_dejan_uno_activo() throws Exception {
    ExecutorService hilos = Executors.newFixedThreadPool(2);
    try {
      CountDownLatch salida = new CountDownLatch(1);
      List<Future<Integer>> resultados = new ArrayList<>();
      for (UUID quien : List.of(ADMIN_1, ADMIN_2)) {
        UUID otro = quien.equals(ADMIN_1) ? ADMIN_2 : ADMIN_1;
        resultados.add(
            hilos.submit(
                () -> {
                  salida.await();
                  return como(
                          quien, "clinica_admin", clinicaA, post(RUTA + "/" + otro + "/desactivar"))
                      .andReturn()
                      .getResponse()
                      .getStatus();
                }));
      }
      salida.countDown();
      List<Integer> estados = new ArrayList<>();
      for (Future<Integer> resultado : resultados) {
        estados.add(resultado.get());
      }
      assertThat(estados).containsExactlyInAnyOrder(200, 409);
    } finally {
      hilos.shutdownNow();
    }
    String uno = filas(ADMIN_1, clinicaA) + "|" + filas(ADMIN_2, clinicaA);
    assertThat(uno).containsOnlyOnce("clinica_admin:ACTIVO");
  }

  @ParameterizedTest(name = "{0} recibe 403")
  @ValueSource(strings = {"recepcionista", "veterinario", "cliente", "super_admin"})
  void solo_el_administrador_de_la_clinica_gestiona_el_personal(String rol) throws Exception {
    UUID persona = UUID.randomUUID();
    String roles = "{\"roles\": [\"recepcionista\"]}";
    como(persona, rol, clinicaA, get(RUTA)).andExpect(status().isForbidden());
    como(
            persona,
            rol,
            clinicaA,
            conCuerpo(
                post(RUTA),
                "{\"correo\": \"%s\", \"nombre\": \"Nueva\",".formatted(CORREO_NUEVA)
                    + " \"roles\": [\"recepcionista\"]}"))
        .andExpect(status().isForbidden());
    como(persona, rol, clinicaA, conCuerpo(put(RUTA + "/" + VETERINARIA + "/roles"), roles))
        .andExpect(status().isForbidden());
    como(persona, rol, clinicaA, post(RUTA + "/" + VETERINARIA + "/desactivar"))
        .andExpect(status().isForbidden());
    como(persona, rol, clinicaA, post(RUTA + "/" + VETERINARIA + "/reactivar"))
        .andExpect(status().isForbidden());

    assertThat(filas(VETERINARIA, clinicaA)).isEqualTo("veterinario:ACTIVO");
    assertThat(filas(NUEVA, clinicaA)).isEmpty();
  }

  @Test
  void sin_token_responde_401_y_no_cambia_nada() throws Exception {
    mockMvc.perform(get(RUTA)).andExpect(status().isUnauthorized());
    mockMvc
        .perform(post(RUTA + "/" + VETERINARIA + "/desactivar"))
        .andExpect(status().isUnauthorized());
    assertThat(filas(VETERINARIA, clinicaA)).isEqualTo("veterinario:ACTIVO");
  }
}
