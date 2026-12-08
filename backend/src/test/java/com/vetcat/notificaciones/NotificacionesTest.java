package com.vetcat.notificaciones;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.vetcat.notificaciones.service.LimpiezaProgramada;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Bandeja de notificaciones: aislamiento, autorización, lectura y retención (NOT-002 a NOT-006).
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
@Import(NotificacionesTest.AdministradorDePrueba.class)
class NotificacionesTest {

  @Container
  static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17.11-alpine");

  @TestConfiguration
  static class AdministradorDePrueba {
    @Bean
    @Primary
    RegistroAdministrador registroAdministrador() {
      return (clinicaId, nombre, correo) -> UUID.randomUUID();
    }

    /** Reloj fijo para probar el borde exacto de la retención sin depender de milisegundos. */
    @Bean
    @Primary
    Clock relojFijo() {
      return Clock.fixed(Instant.now().truncatedTo(ChronoUnit.SECONDS), ZoneOffset.UTC);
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

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;

  private static final UUID VETERINARIO = UUID.nameUUIDFromBytes("veterinario".getBytes());
  private static final UUID CLIENTE = UUID.nameUUIDFromBytes("cliente".getBytes());

  @Autowired MockMvc mockMvc;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;
  @Autowired TokenTenantService tokens;
  @Autowired JdbcTemplate jdbc;
  @Autowired LimpiezaProgramada limpieza;
  @Autowired Clock reloj;

  @BeforeEach
  void prepara() {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B"));
    }
    jdbc.execute("TRUNCATE " + clinicaA.esquema() + ".notificacion RESTART IDENTITY");
    jdbc.execute("TRUNCATE " + clinicaB.esquema() + ".notificacion RESTART IDENTITY");
  }

  private static AltaClinicaRequest alta(String nombre) {
    return new AltaClinicaRequest(
        nombre, "c@vetcat.dev", null, "America/Mexico_City", "Ana", "ana@vetcat.dev");
  }

  private String como(ClinicaResponse clinica, String rol, UUID usuario) {
    return "Bearer " + tokens.emitir(usuario.toString(), clinica.id(), List.of(rol));
  }

  /** Inserta un aviso con la antigüedad indicada, en sintaxis de intervalo de PostgreSQL. */
  private long aviso(ClinicaResponse clinica, UUID usuario, String titulo, String antiguedad) {
    return jdbc.queryForObject(
        "INSERT INTO "
            + clinica.esquema()
            + ".notificacion (usuario_keycloak_id, tipo, titulo, texto, referencia_tipo,"
            + " referencia_id, creada_en) VALUES (?, 'CITA', ?, 'Texto general', 'cita', 7,"
            + " now() - interval '"
            + antiguedad
            + "') RETURNING id",
        Long.class,
        usuario,
        titulo);
  }

  private long aviso(ClinicaResponse clinica, UUID usuario, String titulo) {
    return aviso(clinica, usuario, titulo, "0 minutes");
  }

  /** Inserta un aviso con la fecha exacta indicada, para probar el borde de la retención. */
  private long avisoEn(ClinicaResponse clinica, UUID usuario, String titulo, Instant creadaEn) {
    return jdbc.queryForObject(
        "INSERT INTO "
            + clinica.esquema()
            + ".notificacion (usuario_keycloak_id, tipo, titulo, texto, creada_en)"
            + " VALUES (?, 'CITA', ?, 'Texto general', ?) RETURNING id",
        Long.class,
        usuario,
        titulo,
        OffsetDateTime.ofInstant(creadaEn, ZoneOffset.UTC));
  }

  private boolean existe(ClinicaResponse clinica, long id) {
    return Boolean.TRUE.equals(
        jdbc.queryForObject(
            "SELECT EXISTS (SELECT 1 FROM " + clinica.esquema() + ".notificacion WHERE id = ?)",
            Boolean.class,
            id));
  }

  private boolean leida(ClinicaResponse clinica, long id) {
    return Boolean.TRUE.equals(
        jdbc.queryForObject(
            "SELECT leida_en IS NOT NULL FROM " + clinica.esquema() + ".notificacion WHERE id = ?",
            Boolean.class,
            id));
  }

  @Nested
  class Aislamiento {

    @Test
    void cada_usuario_ve_solo_su_bandeja_y_la_de_su_clinica() throws Exception {
      long propia = aviso(clinicaA, VETERINARIO, "propia");
      aviso(clinicaA, CLIENTE, "de-otro-usuario");
      aviso(clinicaB, VETERINARIO, "de-otra-clinica");

      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .header("Authorization", como(clinicaA, "veterinario", VETERINARIO)))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones.length()").value(1))
          .andExpect(jsonPath("$.data.notificaciones[0].id").value((int) propia))
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("propia"))
          .andExpect(jsonPath("$.data.noLeidas").value(1));
    }

    @Test
    void no_marca_avisos_de_otro_usuario_ni_de_otra_clinica() throws Exception {
      aviso(clinicaA, VETERINARIO, "propia");
      long deOtroUsuario = aviso(clinicaA, CLIENTE, "de-otro");
      aviso(clinicaB, VETERINARIO, "dummy");
      long deOtraClinica = aviso(clinicaB, VETERINARIO, "ajena");

      String token = como(clinicaA, "veterinario", VETERINARIO);
      mockMvc
          .perform(
              put("/api/v1/notificaciones/" + deOtroUsuario + "/leida")
                  .header("Authorization", token))
          .andExpect(status().isNotFound());
      // El id existe en A y en B; solo se toca la fila del usuario y la clínica del token.
      mockMvc
          .perform(
              put("/api/v1/notificaciones/" + deOtraClinica + "/leida")
                  .header("Authorization", token))
          .andExpect(status().isNotFound());

      assertThat(leida(clinicaA, deOtroUsuario)).isFalse();
      assertThat(leida(clinicaB, deOtraClinica)).isFalse();
    }
  }

  @Nested
  class Autorizacion {

    @Test
    void sin_jwt_responde_401() throws Exception {
      mockMvc.perform(get("/api/v1/notificaciones")).andExpect(status().isUnauthorized());
      mockMvc.perform(put("/api/v1/notificaciones/1/leida")).andExpect(status().isUnauthorized());
      mockMvc.perform(put("/api/v1/notificaciones/leidas")).andExpect(status().isUnauthorized());
    }

    @Test
    void un_rol_sin_permiso_recibe_403() throws Exception {
      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .header("Authorization", como(clinicaA, "recepcionista", VETERINARIO)))
          .andExpect(status().isForbidden());
    }

    @Test
    void la_clinica_sale_del_token_y_no_de_un_parametro() throws Exception {
      aviso(clinicaB, VETERINARIO, "solo-de-B");

      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .param("clinicaId", String.valueOf(clinicaB.id()))
                  .header("Authorization", como(clinicaA, "veterinario", VETERINARIO)))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones.length()").value(0));
    }
  }

  @Nested
  class Bandeja {

    @Test
    void lista_del_mas_reciente_al_mas_antiguo_y_respeta_el_limite() throws Exception {
      aviso(clinicaA, VETERINARIO, "antigua", "2 days");
      aviso(clinicaA, VETERINARIO, "reciente", "1 hour");
      aviso(clinicaA, VETERINARIO, "media", "1 day");

      String token = como(clinicaA, "veterinario", VETERINARIO);
      mockMvc
          .perform(get("/api/v1/notificaciones").header("Authorization", token))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("reciente"))
          .andExpect(jsonPath("$.data.notificaciones[1].titulo").value("media"))
          .andExpect(jsonPath("$.data.notificaciones[2].titulo").value("antigua"))
          .andExpect(jsonPath("$.data.notificaciones[0].texto").value("Texto general"))
          .andExpect(jsonPath("$.data.notificaciones[0].referenciaTipo").value("cita"))
          .andExpect(jsonPath("$.data.notificaciones[0].referenciaId").value(7))
          .andExpect(jsonPath("$.data.notificaciones[0].leida").value(false));

      mockMvc
          .perform(
              get("/api/v1/notificaciones").param("limite", "2").header("Authorization", token))
          .andExpect(jsonPath("$.data.notificaciones.length()").value(2));
    }

    @Test
    void recorre_la_bandeja_por_paginas_sin_repetir_ni_ver_avisos_ajenos() throws Exception {
      Instant ayer = reloj.instant().minus(1, ChronoUnit.DAYS);
      aviso(clinicaA, VETERINARIO, "antigua", "2 days");
      // Dos con la misma fecha: el id desempata y ninguna se pierde entre páginas.
      avisoEn(clinicaA, VETERINARIO, "gemela-1", ayer);
      long cursor = avisoEn(clinicaA, VETERINARIO, "gemela-2", ayer);
      long ajeno = aviso(clinicaA, CLIENTE, "de-otro-usuario");
      String token = como(clinicaA, "veterinario", VETERINARIO);

      mockMvc
          .perform(
              get("/api/v1/notificaciones").param("limite", "1").header("Authorization", token))
          .andExpect(jsonPath("$.data.notificaciones[0].id").value((int) cursor))
          .andExpect(jsonPath("$.data.hayMas").value(true));
      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .param("limite", "2")
                  .param("antesDe", String.valueOf(cursor))
                  .header("Authorization", token))
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("gemela-1"))
          .andExpect(jsonPath("$.data.notificaciones[1].titulo").value("antigua"))
          .andExpect(jsonPath("$.data.hayMas").value(false));
      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .param("antesDe", String.valueOf(ajeno))
                  .header("Authorization", token))
          .andExpect(jsonPath("$.data.notificaciones.length()").value(0))
          .andExpect(jsonPath("$.data.hayMas").value(false));
    }

    @Test
    void rechaza_un_limite_fuera_de_rango_en_vez_de_recortarlo() throws Exception {
      String token = como(clinicaA, "veterinario", VETERINARIO);
      for (int limite : new int[] {0, 101}) {
        mockMvc
            .perform(
                get("/api/v1/notificaciones")
                    .param("limite", String.valueOf(limite))
                    .header("Authorization", token))
            .andExpect(status().is(422))
            .andExpect(jsonPath("$.success").value(false));
      }
    }

    @Test
    void el_contador_cuenta_solo_las_no_leidas_y_marcar_una_es_idempotente() throws Exception {
      aviso(clinicaA, VETERINARIO, "una");
      long leida = aviso(clinicaA, VETERINARIO, "dos");
      aviso(clinicaA, VETERINARIO, "tres");

      String token = como(clinicaA, "veterinario", VETERINARIO);
      mockMvc
          .perform(get("/api/v1/notificaciones/contador").header("Authorization", token))
          .andExpect(jsonPath("$.data.noLeidas").value(3));

      for (int vez = 0; vez < 2; vez++) {
        mockMvc
            .perform(
                put("/api/v1/notificaciones/" + leida + "/leida").header("Authorization", token))
            .andExpect(status().isOk());
      }

      mockMvc
          .perform(get("/api/v1/notificaciones/contador").header("Authorization", token))
          .andExpect(jsonPath("$.data.noLeidas").value(2));
    }

    @Test
    void marca_todas_como_leidas_sin_tocar_a_otros_usuarios() throws Exception {
      aviso(clinicaA, VETERINARIO, "una");
      aviso(clinicaA, VETERINARIO, "dos");
      aviso(clinicaA, CLIENTE, "de-otro");

      String token = como(clinicaA, "veterinario", VETERINARIO);
      mockMvc
          .perform(put("/api/v1/notificaciones/leidas").header("Authorization", token))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.noLeidas").value(0));
      mockMvc
          .perform(get("/api/v1/notificaciones/contador").header("Authorization", token))
          .andExpect(jsonPath("$.data.noLeidas").value(0));

      mockMvc
          .perform(
              get("/api/v1/notificaciones/contador")
                  .header("Authorization", como(clinicaA, "cliente", CLIENTE)))
          .andExpect(jsonPath("$.data.noLeidas").value(1));
    }
  }

  @Nested
  class Retencion {

    @Test
    void el_listado_y_el_contador_excluyen_mas_de_90_dias() throws Exception {
      aviso(clinicaA, VETERINARIO, "vigente", "89 days");
      aviso(clinicaA, VETERINARIO, "borde", "89 days 23 hours");
      aviso(clinicaA, VETERINARIO, "vencida", "90 days 1 hour");

      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .header("Authorization", como(clinicaA, "veterinario", VETERINARIO)))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones.length()").value(2))
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("vigente"))
          .andExpect(jsonPath("$.data.notificaciones[1].titulo").value("borde"))
          .andExpect(jsonPath("$.data.noLeidas").value(2));
    }

    @Test
    void el_borde_exacto_de_90_dias_se_conserva_y_un_segundo_mas_se_descarta() throws Exception {
      Instant ahora = reloj.instant();
      avisoEn(clinicaA, VETERINARIO, "exacto", ahora.minus(Duration.ofDays(90)));
      avisoEn(
          clinicaA,
          VETERINARIO,
          "un-segundo-mas",
          ahora.minus(Duration.ofDays(90)).minusSeconds(1));

      mockMvc
          .perform(
              get("/api/v1/notificaciones")
                  .header("Authorization", como(clinicaA, "veterinario", VETERINARIO)))
          .andExpect(status().isOk())
          .andExpect(jsonPath("$.data.notificaciones.length()").value(1))
          .andExpect(jsonPath("$.data.notificaciones[0].titulo").value("exacto"))
          .andExpect(jsonPath("$.data.noLeidas").value(1));
    }

    @Test
    void un_aviso_vencido_no_se_marca_como_leido() throws Exception {
      long vencida = aviso(clinicaA, VETERINARIO, "vencida", "91 days");

      mockMvc
          .perform(
              put("/api/v1/notificaciones/" + vencida + "/leida")
                  .header("Authorization", como(clinicaA, "veterinario", VETERINARIO)))
          .andExpect(status().isNotFound());

      assertThat(leida(clinicaA, vencida)).isFalse();
    }

    @Test
    void la_limpieza_borra_solo_el_tenant_indicado() {
      long vencidaA = aviso(clinicaA, VETERINARIO, "vencida", "91 days");
      long vigenteA = aviso(clinicaA, VETERINARIO, "vigente", "89 days");
      long bordeA =
          avisoEn(clinicaA, VETERINARIO, "borde", reloj.instant().minus(Duration.ofDays(90)));
      long vencidaB = aviso(clinicaB, VETERINARIO, "vencida", "91 days");

      assertThat(limpieza.limpiar(clinicaA.id())).isEqualTo(1);

      assertThat(existe(clinicaA, vencidaA)).isFalse();
      assertThat(existe(clinicaA, vigenteA)).isTrue();
      assertThat(existe(clinicaA, bordeA)).isTrue();
      assertThat(existe(clinicaB, vencidaB)).isTrue();
    }

    @Test
    void una_clinica_rota_no_impide_limpiar_las_demas() {
      ClinicaResponse rota = aprovisionamiento.aprovisionar(alta("Clínica rota"));
      ClinicaResponse sana = aprovisionamiento.aprovisionar(alta("Clínica sana"));
      long vencidaSana = aviso(sana, VETERINARIO, "vencida", "91 days");
      jdbc.execute("DROP SCHEMA " + rota.esquema() + " CASCADE");

      limpieza.corre();

      assertThat(existe(sana, vencidaSana)).isFalse();
    }
  }

  @Nested
  class Deduplicacion {

    @Test
    void un_mismo_evento_no_genera_dos_avisos_para_el_usuario() {
      String sql =
          "INSERT INTO "
              + clinicaA.esquema()
              + ".notificacion (usuario_keycloak_id, tipo, titulo, texto, clave_dedupe)"
              + " VALUES (?, 'CITA', 'uno', 'Texto general', 'cita:7:cancelada')";
      jdbc.update(sql, VETERINARIO);

      assertThatThrownBy(() -> jdbc.update(sql, VETERINARIO))
          .isInstanceOf(DataIntegrityViolationException.class);
    }
  }
}
