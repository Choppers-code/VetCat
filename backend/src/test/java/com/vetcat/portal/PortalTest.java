package com.vetcat.portal;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.atLeastOnce;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.sun.net.httpserver.HttpServer;
import com.vetcat.correo.service.CorreoNoDisponibleException;
import com.vetcat.correo.service.EnviadorDeCorreo;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Portal del cliente con dos clínicas reales (IDA-008 y POR-001): código de vinculación, canje con
 * el token de identidad y mascotas del cliente, con aislamiento, roles, plan y concurrencia.
 */
@ExtendWith(OutputCaptureExtension.class)
@Testcontainers
@SpringBootTest(
    properties = {
      "vetcat.migraciones.tenant=filesystem:../database/migrations/tenant",
      "vetcat.token.clave=clave-de-prueba-con-mas-de-32-bytes-para-hmac"
    })
@AutoConfigureMockMvc
class PortalTest {

  private static final String EMISOR = "http://prueba/realms/vetcat";
  private static final String CODIGO = "/api/v1/portal/propietarios/%d/codigo-vinculacion";
  private static final String INVITACION = "/api/v1/portal/propietarios/%d/invitacion";
  private static final String CANJE = "/api/v1/sesion/vinculaciones";
  private static final String MASCOTAS = "/api/v1/portal/mascotas";

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  private static final RSAKey CLAVE;
  private static final HttpServer JWKS;

  static {
    try {
      CLAVE = new RSAKeyGenerator(2048).keyID("prueba").generate();
      JWKS = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
      JWKS.createContext(
          "/certs",
          intercambio -> {
            byte[] cuerpo = new JWKSet(CLAVE.toPublicJWK()).toString().getBytes(UTF_8);
            intercambio.getResponseHeaders().add("Content-Type", "application/json");
            intercambio.sendResponseHeaders(200, cuerpo.length);
            try (OutputStream salida = intercambio.getResponseBody()) {
              salida.write(cuerpo);
            }
          });
      JWKS.start();
    } catch (Exception excepcion) {
      throw new IllegalStateException("No se pudo levantar el JWKS de prueba", excepcion);
    }
  }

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
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.datasource.url", POSTGRES::getJdbcUrl);
    registro.add("spring.datasource.username", POSTGRES::getUsername);
    registro.add("spring.datasource.password", POSTGRES::getPassword);
    registro.add("vetcat.identidad.emisor", () -> EMISOR);
    registro.add(
        "vetcat.identidad.jwk-set-uri",
        () -> "http://127.0.0.1:" + JWKS.getAddress().getPort() + "/certs");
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
  private static ClinicaResponse sinPortal;

  private static final UUID ANA = UUID.randomUUID();
  private static final UUID BETO = UUID.randomUUID();
  private static final UUID PERSONAL = UUID.randomUUID();

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  @MockitoBean EnviadorDeCorreo enviador;

  /**
   * A y B tienen portal; la tercera no. En A: propietario 1 con Luna y Max, y 2 con Rex. En B:
   * propietario 1 con Nube y 2 con Pipo, Toto y Kira; la mascota 4 solo existe en B.
   */
  @BeforeEach
  void preparaLasClinicas() throws SQLException {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
      sinPortal = aprovisionamiento.aprovisionar(alta("Clínica C", "c@vetcat.dev"));
      long conPortal = nuevoPlan("portal_cliente");
      long sinFuncion = nuevoPlan("recordatorios");
      ejecuta(
          "UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d"
              .formatted(conPortal, clinicaA.id()));
      ejecuta(
          "UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d"
              .formatted(conPortal, clinicaB.id()));
      ejecuta(
          "UPDATE catalogo.clinica SET plan_id = %d WHERE id = %d"
              .formatted(sinFuncion, sinPortal.id()));
    }
    ejecuta("DELETE FROM catalogo.codigo_vinculacion");
    ejecuta("DELETE FROM catalogo.usuario_clinica WHERE rol = 'cliente'");
    siembra(clinicaA, "('Luna','GATO',1),('Max','PERRO',1),('Rex','PERRO',2)");
    siembra(clinicaB, "('Nube','GATO',1),('Pipo','PERRO',2),('Toto','PERRO',2),('Kira','GATO',2)");
    siembra(sinPortal, "('Sol','GATO',1)");
  }

  private static void siembra(ClinicaResponse clinica, String mascotas) throws SQLException {
    ejecuta(
        """
        TRUNCATE %1$s.mascota, %1$s.propietario RESTART IDENTITY CASCADE;
        INSERT INTO %1$s.propietario (nombre, telefono, correo) VALUES
            ('Ana', '5511111111', 'ana@vetcat.test'),
            ('Beto', '5522222222', 'beto@vetcat.test');
        INSERT INTO %1$s.mascota (nombre, especie, propietario_id) VALUES %2$s
        """
            .formatted(clinica.esquema(), mascotas));
  }

  private static long nuevoPlan(String funcion) throws SQLException {
    long plan =
        Long.parseLong(
            consulta(
                "INSERT INTO catalogo.plan (nombre) VALUES ('Plan " + funcion + "') RETURNING id"));
    ejecuta(
        "INSERT INTO catalogo.plan_funcion (plan_id, funcion) VALUES (%d, '%s')"
            .formatted(plan, funcion));
    return plan;
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, "America/Mexico_City", "Ana", correo);
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String consulta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }

  private static String resumen(String codigoNormalizado) throws Exception {
    return HexFormat.of()
        .formatHex(MessageDigest.getInstance("SHA-256").digest(codigoNormalizado.getBytes(UTF_8)));
  }

  private static String tokenDeIdentidad(UUID cuenta) {
    Instant ahora = Instant.now().truncatedTo(ChronoUnit.SECONDS);
    JwtClaimsSet reclamaciones =
        JwtClaimsSet.builder()
            .issuer(EMISOR)
            .subject(cuenta.toString())
            .issuedAt(ahora)
            .expiresAt(ahora.plus(5, ChronoUnit.MINUTES))
            .build();
    JwsHeader cabecera = JwsHeader.with(SignatureAlgorithm.RS256).keyId(CLAVE.getKeyID()).build();
    return new NimbusJwtEncoder(new ImmutableJWKSet<>(new JWKSet(CLAVE)))
        .encode(JwtEncoderParameters.from(cabecera, reclamaciones))
        .getTokenValue();
  }

  private ResultActions comoPersonal(
      String rol, ClinicaResponse clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(PERSONAL.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private ResultActions canjea(UUID cuenta, String codigo) throws Exception {
    return mockMvc.perform(
        post(CANJE)
            .header("Authorization", "Bearer " + tokenDeIdentidad(cuenta))
            .contentType(MediaType.APPLICATION_JSON)
            .content("{\"codigo\": \"%s\"}".formatted(codigo)));
  }

  /** Genera el código de la ficha como recepcionista de la clínica. */
  private String generaCodigo(ClinicaResponse clinica, long propietario) throws Exception {
    String cuerpo =
        comoPersonal("recepcionista", clinica, post(CODIGO.formatted(propietario)))
            .andExpect(status().isCreated())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(cuerpo, "$.data.codigo");
  }

  private ResultActions invita(String rol, ClinicaResponse clinica, long propietario)
      throws Exception {
    return comoPersonal(rol, clinica, post(INVITACION.formatted(propietario)));
  }

  /** El último código que viajó en un correo: nunca está en la respuesta. */
  private String ultimoCodigoEnviado() {
    ArgumentCaptor<String> cuerpo = ArgumentCaptor.forClass(String.class);
    verify(enviador, atLeastOnce()).enviar(any(), any(), cuerpo.capture());
    Matcher codigo =
        Pattern.compile("[A-Z2-9]{5}-[A-Z2-9]{5}").matcher(cuerpo.getAllValues().getLast());
    assertThat(codigo.find()).isTrue();
    return codigo.group();
  }

  /** Abre la sesión de la clínica con el token de identidad y devuelve el token de tenant. */
  private String abreSesion(UUID cuenta, ClinicaResponse clinica) throws Exception {
    String cuerpo =
        mockMvc
            .perform(
                post("/api/v1/sesion/clinicas/" + clinica.id())
                    .header("Authorization", "Bearer " + tokenDeIdentidad(cuenta)))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsString();
    return JsonPath.read(cuerpo, "$.data.token");
  }

  private ResultActions mascotasDe(String tokenDeClinica, String ruta) throws Exception {
    return mockMvc.perform(get(ruta).header("Authorization", "Bearer " + tokenDeClinica));
  }

  private static String vinculaciones(ClinicaResponse clinica) throws SQLException {
    return consulta(
        "SELECT coalesce(string_agg(propietario_id || ':' || keycloak_id, ',' ORDER BY propietario_id), '')"
            + " FROM %s.vinculacion_portal".formatted(clinica.esquema()));
  }

  @Test
  void la_invitacion_reenvia_el_codigo_de_dos_dias_y_el_anterior_ya_no_sirve() throws Exception {
    invita("recepcionista", clinicaA, 1)
        .andExpect(status().isAccepted())
        .andExpect(jsonPath("$.data.expiraEn").exists())
        .andExpect(jsonPath("$.data.codigo").doesNotExist());
    String primero = ultimoCodigoEnviado();
    assertThat(
            consulta(
                "SELECT round(extract(epoch FROM max(expira_en) - max(creado_en)) / 3600)"
                    + " FROM catalogo.codigo_vinculacion"))
        .isEqualTo("48");

    invita("recepcionista", clinicaA, 1).andExpect(status().isAccepted());
    String segundo = ultimoCodigoEnviado();
    assertThat(
            consulta(
                "SELECT count(*) FROM catalogo.codigo_vinculacion"
                    + " WHERE usado_en IS NULL AND expira_en > now()"))
        .isEqualTo("1");

    canjea(ANA, primero).andExpect(status().is(422));
    canjea(ANA, segundo).andExpect(status().isOk());
  }

  @Test
  void la_invitacion_es_de_la_clinica_del_token_y_de_una_ficha_activa() throws Exception {
    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono, correo)".formatted(clinicaB.esquema())
            + " VALUES ('Carla', '5533333333', 'carla@b.test')");
    invita("recepcionista", clinicaA, 3).andExpect(status().isNotFound());
    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 2".formatted(clinicaA.esquema()));
    invita("recepcionista", clinicaA, 2).andExpect(status().isNotFound());
    verifyNoInteractions(enviador);

    invita("recepcionista", clinicaA, 1).andExpect(status().isAccepted());
    canjea(ANA, ultimoCodigoEnviado())
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.clinicaId").value(clinicaA.id()));
  }

  @Test
  void una_ficha_sin_correo_no_se_invita_ni_gasta_codigo() throws Exception {
    ejecuta(
        "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Sin Correo', '5544444444')"
            .formatted(clinicaA.esquema()));
    invita("recepcionista", clinicaA, 3)
        .andExpect(status().is(422))
        .andExpect(
            jsonPath("$.message")
                .value("El propietario no tiene correo registrado para invitarlo"));
    verifyNoInteractions(enviador);
    assertThat(consulta("SELECT count(*) FROM catalogo.codigo_vinculacion")).isEqualTo("0");
  }

  @Test
  void si_el_correo_no_esta_disponible_responde_503_y_el_codigo_manual_sigue() throws Exception {
    doThrow(new CorreoNoDisponibleException()).when(enviador).enviar(any(), any(), any());

    invita("recepcionista", clinicaA, 1)
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(
            jsonPath("$.message")
                .value("El envío de correo no está disponible: no se pudo enviar la invitación"));

    comoPersonal("recepcionista", clinicaA, post(CODIGO.formatted(1)))
        .andExpect(status().isCreated());
  }

  @Test
  void el_codigo_no_aparece_en_la_respuesta_ni_en_el_log(CapturedOutput salida) throws Exception {
    String respuesta =
        invita("recepcionista", clinicaA, 1)
            .andExpect(status().isAccepted())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String codigo = ultimoCodigoEnviado();
    assertThat(respuesta).doesNotContain(codigo).doesNotContain(codigo.replace("-", ""));
    assertThat(salida).doesNotContain(codigo).doesNotContain(codigo.replace("-", ""));
  }

  @Test
  void del_codigo_a_ver_las_mascotas_de_su_propietario_y_solo_las_suyas() throws Exception {
    String codigo = generaCodigo(clinicaA, 1);
    assertThat(codigo).matches("[A-Z2-9]{5}-[A-Z2-9]{5}");
    assertThat(
            consulta(
                "SELECT count(*) FROM catalogo.codigo_vinculacion WHERE codigo_hash = '"
                    + codigo.replace("-", "")
                    + "'"))
        .as("el código no se guarda en claro")
        .isEqualTo("0");

    canjea(ANA, codigo.toLowerCase())
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.clinicaId").value(clinicaA.id()))
        .andExpect(jsonPath("$.data.clinicaNombre").value("Clínica A"));

    assertThat(vinculaciones(clinicaA)).isEqualTo("1:" + ANA);
    assertThat(vinculaciones(clinicaB)).as("la otra clínica no cambia").isEmpty();

    String token = abreSesion(ANA, clinicaA);
    mascotasDe(token, MASCOTAS)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].nombre").value("Luna"))
        .andExpect(jsonPath("$.data[1].nombre").value("Max"))
        .andExpect(jsonPath("$.data[0].propietarioId").doesNotExist())
        .andExpect(jsonPath("$.data[0].notas").doesNotExist());
  }

  @Test
  void dos_propietarios_de_la_misma_clinica_no_ven_lo_del_otro() throws Exception {
    canjea(ANA, generaCodigo(clinicaA, 1)).andExpect(status().isOk());
    canjea(BETO, generaCodigo(clinicaA, 2)).andExpect(status().isOk());

    String deAna = abreSesion(ANA, clinicaA);
    String deBeto = abreSesion(BETO, clinicaA);

    mascotasDe(deBeto, MASCOTAS)
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].nombre").value("Rex"));
    mascotasDe(deAna, MASCOTAS + "/3").andExpect(status().isNotFound());
    mascotasDe(deAna, MASCOTAS + "/999").andExpect(status().isNotFound());
    mascotasDe(deAna, MASCOTAS + "/1").andExpect(status().isOk());
  }

  @Test
  void una_cuenta_en_dos_clinicas_ve_solo_la_clinica_de_su_token() throws Exception {
    canjea(ANA, generaCodigo(clinicaA, 1)).andExpect(status().isOk());
    canjea(ANA, generaCodigo(clinicaB, 2)).andExpect(status().isOk());

    String enA = abreSesion(ANA, clinicaA);
    String enB = abreSesion(ANA, clinicaB);

    mascotasDe(enA, MASCOTAS).andExpect(jsonPath("$.data.length()").value(2));
    mascotasDe(enB, MASCOTAS)
        .andExpect(jsonPath("$.data.length()").value(3))
        .andExpect(jsonPath("$.data[0].nombre").value("Kira"));
    // La mascota 4 existe solo en B: con el token de A no existe.
    mascotasDe(enA, MASCOTAS + "/4").andExpect(status().isNotFound());
    mascotasDe(enB, MASCOTAS + "/4").andExpect(status().isOk());
  }

  @Test
  void sin_vincular_no_ve_mascotas_y_se_le_dice_como_hacerlo() throws Exception {
    // Una cuenta ya miembro de la clínica como cliente, pero sin ficha vinculada.
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('%s', %d, 'cliente')"
            .formatted(ANA, clinicaA.id()));
    mascotasDe(abreSesion(ANA, clinicaA), MASCOTAS)
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.message").value("Pídele a tu clínica un código de vinculación"))
        .andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void vencido_usado_e_inexistente_dan_el_mismo_mensaje() throws Exception {
    String vencido = generaCodigo(clinicaA, 1);
    ejecuta(
        "UPDATE catalogo.codigo_vinculacion SET creado_en = now() - interval '3 days',"
            + " expira_en = now() - interval '1 second'");
    String usado = generaCodigo(clinicaA, 2);
    canjea(BETO, usado).andExpect(status().isOk());

    String mensaje = "El código no es válido o ya venció";
    for (String candidato : List.of(vencido, usado, "ZZZZZ-ZZZZZ", "corto", "AAAAA-0O1IL")) {
      canjea(ANA, candidato)
          .andExpect(status().is(422))
          .andExpect(jsonPath("$.success").value(false))
          .andExpect(jsonPath("$.message").value(mensaje));
    }
    assertThat(vinculaciones(clinicaA)).isEqualTo("2:" + BETO);
  }

  @Test
  void un_codigo_nuevo_reemplaza_al_anterior_y_el_vigente_expira_en_dos_dias() throws Exception {
    String primero = generaCodigo(clinicaA, 1);
    String segundo = generaCodigo(clinicaA, 1);

    canjea(ANA, primero).andExpect(status().is(422));
    canjea(ANA, segundo).andExpect(status().isOk());

    String horas =
        consulta(
            "SELECT round(extract(epoch FROM max(expira_en) - max(creado_en)) / 3600)"
                + " FROM catalogo.codigo_vinculacion");
    assertThat(horas).isEqualTo("48");
  }

  @Test
  void un_propietario_ya_vinculado_a_otra_cuenta_rechaza_otro_codigo() throws Exception {
    canjea(ANA, generaCodigo(clinicaA, 1)).andExpect(status().isOk());

    // Generar uno nuevo para una ficha con cuenta se rechaza.
    comoPersonal("clinica_admin", clinicaA, post(CODIGO.formatted(1)))
        .andExpect(status().isConflict());

    // Un código que ya existiera para esa ficha tampoco vincula a otra cuenta.
    ejecuta(
        "INSERT INTO catalogo.codigo_vinculacion (clinica_id, propietario_id, codigo_hash,"
            + " creado_por, expira_en) VALUES (%d, 1, '%s', '%s', now() + interval '1 day')"
                .formatted(clinicaA.id(), resumen("ABCDEFGHJK"), PERSONAL));
    canjea(BETO, "ABCDE-FGHJK")
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.message").value("Este propietario ya está vinculado a otra cuenta"));
    assertThat(vinculaciones(clinicaA)).isEqualTo("1:" + ANA);
    assertThat(
            consulta(
                "SELECT count(*) FROM catalogo.usuario_clinica WHERE keycloak_id = '%s'"
                    .formatted(BETO)))
        .as("la cuenta rechazada no entra a la clínica")
        .isEqualTo("0");
  }

  @Test
  void dos_canjes_simultaneos_del_mismo_codigo_vinculan_una_sola_cuenta() throws Exception {
    String codigo = generaCodigo(clinicaA, 1);
    ExecutorService hilos = Executors.newFixedThreadPool(2);
    List<Integer> estados = new ArrayList<>();
    try {
      CountDownLatch salida = new CountDownLatch(1);
      List<Future<Integer>> resultados = new ArrayList<>();
      for (UUID cuenta : List.of(ANA, BETO)) {
        resultados.add(
            hilos.submit(
                () -> {
                  salida.await();
                  return canjea(cuenta, codigo).andReturn().getResponse().getStatus();
                }));
      }
      salida.countDown();
      for (Future<Integer> resultado : resultados) {
        estados.add(resultado.get());
      }
    } finally {
      hilos.shutdownNow();
    }

    assertThat(estados).filteredOn(estado -> estado == 200).hasSize(1);
    assertThat(estados).filteredOn(estado -> estado != 200).allMatch(e -> e == 409 || e == 422);
    assertThat(consulta("SELECT count(*) FROM %s.vinculacion_portal".formatted(clinicaA.esquema())))
        .isEqualTo("1");
    assertThat(
            consulta(
                "SELECT count(*) FROM catalogo.usuario_clinica WHERE rol = 'cliente' AND clinica_id = "
                    + clinicaA.id()))
        .isEqualTo("1");
  }

  @Test
  void una_ficha_dada_de_baja_no_genera_codigo_ni_muestra_mascotas_hasta_reactivarse()
      throws Exception {
    canjea(ANA, generaCodigo(clinicaA, 1)).andExpect(status().isOk());
    String token = abreSesion(ANA, clinicaA);

    ejecuta("UPDATE %s.propietario SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));
    mascotasDe(token, MASCOTAS).andExpect(jsonPath("$.data.length()").value(0));
    mascotasDe(token, MASCOTAS + "/1").andExpect(status().isNotFound());
    comoPersonal("recepcionista", clinicaA, post(CODIGO.formatted(1)))
        .andExpect(status().isNotFound());

    ejecuta("UPDATE %s.propietario SET activo = true WHERE id = 1".formatted(clinicaA.esquema()));
    mascotasDe(token, MASCOTAS).andExpect(jsonPath("$.data.length()").value(2));
  }

  @Test
  void el_codigo_de_una_ficha_ajena_a_la_clinica_del_token_no_existe() throws Exception {
    // El propietario 7 no existe en A (aunque B tenga propietarios): 404 y nada en el catálogo.
    comoPersonal("recepcionista", clinicaA, post(CODIGO.formatted(7)))
        .andExpect(status().isNotFound());
    assertThat(consulta("SELECT count(*) FROM catalogo.codigo_vinculacion")).isEqualTo("0");
  }

  @Test
  void sin_la_funcion_portal_cliente_nada_del_modulo_funciona_y_la_otra_clinica_si()
      throws Exception {
    comoPersonal("recepcionista", sinPortal, post(CODIGO.formatted(1))).andExpect(status().is(422));
    invita("recepcionista", sinPortal, 1).andExpect(status().is(422));
    ejecuta(
        "INSERT INTO catalogo.codigo_vinculacion (clinica_id, propietario_id, codigo_hash,"
            + " creado_por, expira_en) VALUES (%d, 1, '%s', '%s', now() + interval '1 day')"
                .formatted(sinPortal.id(), resumen("KKKKKMMMMM"), PERSONAL));
    canjea(ANA, "KKKKK-MMMMM").andExpect(status().is(422));
    assertThat(vinculaciones(sinPortal)).isEmpty();

    // El cliente vinculado en una clínica con la función sigue entrando mientras la otra la pierde.
    canjea(ANA, generaCodigo(clinicaA, 1)).andExpect(status().isOk());
    ejecuta(
        "INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol) VALUES ('%s', %d, 'cliente')"
            .formatted(ANA, sinPortal.id()));
    mascotasDe(abreSesion(ANA, sinPortal), MASCOTAS).andExpect(status().is(422));
    mascotasDe(abreSesion(ANA, clinicaA), MASCOTAS).andExpect(status().isOk());
  }

  @ParameterizedTest(name = "{0} no genera el código")
  @ValueSource(strings = {"veterinario", "cliente", "super_admin"})
  void solo_el_administrador_y_la_recepcionista_generan_codigos(String rol) throws Exception {
    comoPersonal(rol, clinicaA, post(CODIGO.formatted(1))).andExpect(status().isForbidden());
    invita(rol, clinicaA, 1).andExpect(status().isForbidden());
    verifyNoInteractions(enviador);
    assertThat(consulta("SELECT count(*) FROM catalogo.codigo_vinculacion")).isEqualTo("0");
  }

  @Test
  void el_administrador_y_la_recepcionista_si_generan_y_sin_token_responde_401() throws Exception {
    comoPersonal("clinica_admin", clinicaA, post(CODIGO.formatted(1)))
        .andExpect(status().isCreated());
    comoPersonal("recepcionista", clinicaA, post(CODIGO.formatted(2)))
        .andExpect(status().isCreated());
    invita("clinica_admin", clinicaA, 1).andExpect(status().isAccepted());
    invita("recepcionista", clinicaA, 1).andExpect(status().isAccepted());
    mockMvc.perform(post(CODIGO.formatted(1))).andExpect(status().isUnauthorized());
    mockMvc.perform(post(INVITACION.formatted(1))).andExpect(status().isUnauthorized());
    mockMvc
        .perform(post(CANJE).contentType(MediaType.APPLICATION_JSON).content("{\"codigo\":\"x\"}"))
        .andExpect(status().isUnauthorized());
  }

  @ParameterizedTest(name = "{0} no entra a las mascotas del cliente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "veterinario", "super_admin"})
  void solo_el_cliente_entra_a_sus_mascotas(String rol) throws Exception {
    comoPersonal(rol, clinicaA, get(MASCOTAS)).andExpect(status().isForbidden());
    comoPersonal(rol, clinicaA, get(MASCOTAS + "/1")).andExpect(status().isForbidden());
    mockMvc.perform(get(MASCOTAS)).andExpect(status().isUnauthorized());
  }

  @Test
  void el_token_de_clinica_no_sirve_para_canjear() throws Exception {
    String tokenDeClinica = tokens.emitir(ANA.toString(), clinicaA.id(), List.of("cliente"));
    mockMvc
        .perform(
            post(CANJE)
                .header("Authorization", "Bearer " + tokenDeClinica)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"codigo\":\"ABCDE-FGHJK\"}"))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void el_esquema_admite_una_sola_cuenta_por_propietario_y_codigos_unicos() throws SQLException {
    ejecuta(
        "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (1, '%s')"
            .formatted(clinicaA.esquema(), ANA));
    assertThatThrownBy(
            () ->
                ejecuta(
                    "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (1, '%s')"
                        .formatted(clinicaA.esquema(), BETO)))
        .hasMessageContaining("vinculacion_portal_propietario_unico");
    // Una cuenta sí puede vincular varias fichas.
    ejecuta(
        "INSERT INTO %s.vinculacion_portal (propietario_id, keycloak_id) VALUES (2, '%s')"
            .formatted(clinicaA.esquema(), ANA));

    String insercion =
        "INSERT INTO catalogo.codigo_vinculacion (clinica_id, propietario_id, codigo_hash,"
            + " creado_por, expira_en) VALUES (%d, 1, '%s', '%s', now() + interval '1 day')";
    String hash = "a".repeat(64);
    ejecuta(insercion.formatted(clinicaA.id(), hash, PERSONAL));
    assertThatThrownBy(() -> ejecuta(insercion.formatted(clinicaB.id(), hash, PERSONAL)))
        .hasMessageContaining("codigo_vinculacion_hash_unico");
    assertThatThrownBy(
            () -> ejecuta(insercion.formatted(clinicaA.id(), "no-es-un-resumen", PERSONAL)))
        .hasMessageContaining("codigo_vinculacion_hash_valido");
  }
}
