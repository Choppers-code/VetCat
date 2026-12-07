package com.vetcat.expediente;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AprovisionamientoClinicaService;
import com.vetcat.plataforma.service.RegistroAdministrador;
import com.vetcat.security.TokenTenantService;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import javax.imageio.ImageIO;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.openpdf.text.pdf.PdfReader;
import org.openpdf.text.pdf.parser.PdfTextExtractor;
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
 * Consultas del expediente con dos clínicas reales (EXP-001 a EXP-008): aislamiento, roles,
 * versiones, auditoría, cierre atómico con la cita y concurrencia.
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
class ExpedienteTest {

  private static final String CONSULTAS = "/api/v1/consultas";
  private static final ZoneId ZONA = ZoneId.of("America/Mexico_City");
  private static final UUID VET1 = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000001");
  private static final UUID VET2 = UUID.fromString("c2d10b20-c7c6-4f82-bf11-000000000002");
  private static final String COMPLETA =
      """
      {"versionBase": %d, "motivo": "Vómito", "pesoKg": %s, "temperaturaC": 38.5,
       "anamnesis": "Desde ayer", "exploracion": "Abdomen blando",
       "diagnosticos": ["Gastritis"], "tratamientos": ["Dieta blanda"],
       "notas": ["Revisar en 3 días"],
       "medicamentos": [{"nombre": "Omeprazol", "dosis": "5 mg", "frecuencia": "cada 24 h",
                         "duracion": "5 días", "indicaciones": "En ayunas"}]}""";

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

  private static ClinicaResponse clinicaA;
  private static ClinicaResponse clinicaB;

  @Autowired MockMvc mockMvc;
  @Autowired TokenTenantService tokens;
  @Autowired AprovisionamientoClinicaService aprovisionamiento;

  /**
   * Cada clínica tiene a Ana con Luna (1) y Max (2, sin peso); la B, además, a Kira (3), que no
   * existe en la A. Los veterinarios 1 y 2 son de las dos clínicas.
   */
  @BeforeEach
  void preparaDosClinicas() throws SQLException {
    if (clinicaA == null) {
      clinicaA = aprovisionamiento.aprovisionar(alta("Clínica A", "a@vetcat.dev"));
      clinicaB = aprovisionamiento.aprovisionar(alta("Clínica B", "b@vetcat.dev"));
    }
    for (ClinicaResponse clinica : List.of(clinicaA, clinicaB)) {
      String e = clinica.esquema();
      ejecuta(
          "TRUNCATE %1$s.consulta, %1$s.cita, %1$s.consultorio, %1$s.auditoria, %1$s.mascota,"
                  .formatted(e)
              + " %1$s.propietario RESTART IDENTITY CASCADE".formatted(e));
      ejecuta(
          "INSERT INTO %s.propietario (nombre, telefono) VALUES ('Ana', '5511111111')"
              .formatted(e));
      ejecuta(
          "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Luna', 'GATO'),"
                  .formatted(e)
              + " (1, 'Max', 'PERRO')");
      ejecuta("INSERT INTO %s.consultorio (nombre) VALUES ('Consultorio 1')".formatted(e));
      for (UUID vet : List.of(VET1, VET2)) {
        String nombre = vet.equals(VET1) ? "Dra. Ana" : "Dr. Beto";
        ejecuta(
            ("INSERT INTO catalogo.usuario_clinica (keycloak_id, clinica_id, rol, nombre)"
                    + " VALUES ('%s', %d, 'veterinario', '%s')"
                    + " ON CONFLICT (keycloak_id, clinica_id, rol)"
                    + " DO UPDATE SET nombre = EXCLUDED.nombre")
                .formatted(vet, clinica.id(), nombre));
      }
    }
    ejecuta(
        "INSERT INTO %s.mascota (propietario_id, nombre, especie) VALUES (1, 'Kira', 'GATO')"
            .formatted(clinicaB.esquema()));
  }

  // ---------- Abrir ----------

  @Test
  void abre_una_consulta_sin_cita_a_nombre_del_veterinario_del_token() throws Exception {
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"mascotaId\": 1}")
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.data.estado").value("ABIERTA"))
        .andExpect(jsonPath("$.data.numeroVersion").value(0))
        .andExpect(jsonPath("$.data.mascotaId").doesNotExist());

    assertThat(valor("SELECT cita_id IS NULL FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo("t");
    assertThat(
            valor("SELECT veterinario_keycloak_id FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo(VET1.toString());
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'CONSULTA_ABIERTA'")).isEqualTo("1");
    assertThat(cuenta(clinicaB, "consulta", "true")).isEqualTo("0");
  }

  @Test
  void no_abre_con_datos_incompletos_ni_sobre_mascotas_ajenas_o_inactivas() throws Exception {
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{}").andExpect(status().is(422));
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"mascotaId\": 1, \"citaId\": 1}")
        .andExpect(status().is(422));
    // Kira (3) solo existe en la clínica B; en la A es una mascota inexistente.
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"mascotaId\": 3}")
        .andExpect(status().isNotFound());
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 2".formatted(clinicaA.esquema()));
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"mascotaId\": 2}")
        .andExpect(status().isNotFound());
    assertThat(cuenta(clinicaA, "consulta", "true")).isEqualTo("0");
  }

  @Test
  void abre_desde_una_cita_confirmada_y_confirma_la_pendiente() throws Exception {
    long pendiente = cita(clinicaA, VET1, "PENDIENTE", 1);
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(pendiente))
        .andExpect(status().isCreated());
    assertThat(estadoCita(clinicaA, pendiente)).isEqualTo("CONFIRMADA");
    assertThat(valor("SELECT cita_id FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo(String.valueOf(pendiente));
  }

  @Test
  void rechaza_citas_ajenas_inexistentes_repetidas_o_que_no_admiten_consulta() throws Exception {
    long deVet2 = cita(clinicaA, VET2, "CONFIRMADA", 1);
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(deVet2))
        .andExpect(status().isForbidden());
    assertThat(estadoCita(clinicaA, deVet2)).isEqualTo("CONFIRMADA");

    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": 999}")
        .andExpect(status().isNotFound());

    long cancelada = cita(clinicaA, VET1, "CANCELADA", 1);
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(cancelada))
        .andExpect(status().isConflict());

    long propia = cita(clinicaA, VET1, "CONFIRMADA", 1);
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(propia))
        .andExpect(status().isCreated());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(propia))
        .andExpect(status().isConflict());
    assertThat(cuenta(clinicaA, "consulta", "true")).isEqualTo("1");

    // Una cita de la clínica B no existe para la A, aunque el identificador coincida.
    long soloEnB = 0;
    for (int i = 0; i < 5; i++) {
      soloEnB = cita(clinicaB, VET1, "CONFIRMADA", 1);
    }
    como(VET1, "veterinario", clinicaA, post(CONSULTAS), "{\"citaId\": %d}".formatted(soloEnB))
        .andExpect(status().isNotFound());
  }

  @Test
  void dos_aperturas_simultaneas_sobre_la_misma_cita_crean_una_sola_consulta() throws Exception {
    long cita = cita(clinicaA, VET1, "CONFIRMADA", 1);
    List<Integer> estados =
        enParalelo(
            2,
            () ->
                estado(
                    como(
                        VET1,
                        "veterinario",
                        clinicaA,
                        post(CONSULTAS),
                        "{\"citaId\": %d}".formatted(cita))));

    assertThat(estados).containsExactlyInAnyOrder(201, 409);
    assertThat(cuenta(clinicaA, "consulta", "true")).isEqualTo("1");
  }

  // ---------- Guardar y versiones ----------

  @Test
  void cada_guardado_es_una_version_nueva_y_las_anteriores_quedan_intactas() throws Exception {
    long id = abre(clinicaA, 1);

    guarda(id, 0, "12.5")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.numeroVersion").value(1));
    guarda(id, 1, "13.0")
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.numeroVersion").value(2))
        .andExpect(jsonPath("$.data.motivo").doesNotExist());

    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones/1"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.pesoKg").value(12.5))
        .andExpect(jsonPath("$.data.diagnosticos[0]").value("Gastritis"))
        .andExpect(jsonPath("$.data.medicamentos[0].nombre").value("Omeprazol"))
        .andExpect(jsonPath("$.data.autorKeycloakId").value(VET1.toString()));
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id))
        .andExpect(jsonPath("$.data.version.numero").value(2))
        .andExpect(jsonPath("$.data.version.pesoKg").value(13.0));
    assertThat(cuenta(clinicaA, "consulta_version", "consulta_id = " + id)).isEqualTo("2");
  }

  @Test
  void rechaza_guardar_sobre_una_version_que_ya_no_es_la_ultima() throws Exception {
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());

    guarda(id, 0, "99.0").andExpect(status().isConflict());
    guarda(id, 5, "99.0").andExpect(status().isConflict());
    assertThat(cuenta(clinicaA, "consulta_version", "consulta_id = " + id)).isEqualTo("1");
  }

  @Test
  void de_dos_guardados_simultaneos_sobre_la_misma_version_solo_uno_se_guarda() throws Exception {
    long id = abre(clinicaA, 1);
    List<Integer> estados = enParalelo(2, () -> estado(guarda(id, 0, "12.5")));

    assertThat(estados).containsExactlyInAnyOrder(200, 409);
    assertThat(cuenta(clinicaA, "consulta_version", "consulta_id = " + id)).isEqualTo("1");
  }

  @Test
  void valida_peso_temperatura_y_textos_vacios() throws Exception {
    long id = abre(clinicaA, 1);
    for (String cuerpo :
        List.of(
            "{\"versionBase\": 0, \"pesoKg\": 0}",
            "{\"versionBase\": 0, \"pesoKg\": -2}",
            "{\"versionBase\": 0, \"temperaturaC\": 0}",
            "{\"versionBase\": 0, \"diagnosticos\": [\"  \"]}",
            "{\"versionBase\": 0, \"medicamentos\": [{\"nombre\": \"X\"}]}",
            "{\"motivo\": \"sin versión base\"}")) {
      como(VET1, "veterinario", clinicaA, put(CONSULTAS + "/" + id), cuerpo)
          .andExpect(status().is(422));
    }
    assertThat(cuenta(clinicaA, "consulta_version", "true")).isEqualTo("0");
  }

  @Test
  void otro_veterinario_de_la_clinica_continua_y_corrige_con_su_nombre() throws Exception {
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());
    como(VET2, "veterinario", clinicaA, put(CONSULTAS + "/" + id), cuerpo(1, "12.5"))
        .andExpect(status().isOk());

    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones/2"))
        .andExpect(jsonPath("$.data.autorKeycloakId").value(VET2.toString()));
  }

  @Test
  void lista_las_versiones_con_los_campos_que_cambio_cada_una() throws Exception {
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, put(CONSULTAS + "/" + id), cuerpo(1, "13.0"))
        .andExpect(status().isOk());

    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(2))
        .andExpect(jsonPath("$.data[0].numero").value(2))
        .andExpect(jsonPath("$.data[0].camposCambiados.length()").value(1))
        .andExpect(jsonPath("$.data[0].camposCambiados[0]").value("pesoKg"))
        .andExpect(jsonPath("$.data[1].numero").value(1))
        .andExpect(jsonPath("$.data[1].camposCambiados.length()").value(9));
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones/9"))
        .andExpect(status().isNotFound());
  }

  // ---------- Leer con auditoría ----------

  @Test
  void cada_lectura_deja_su_registro_y_solo_leen_veterinario_y_administrador() throws Exception {
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());

    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id)).andExpect(status().isOk());
    como(UUID.randomUUID(), "clinica_admin", clinicaA, get(CONSULTAS + "/" + id))
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones"))
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id + "/versiones/1"))
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/1/consultas"))
        .andExpect(status().isOk());

    assertThat(cuenta(clinicaA, "auditoria", "accion = 'CONSULTA_LEIDA' AND entidad_id = " + id))
        .isEqualTo("2");
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'VERSIONES_LEIDAS'")).isEqualTo("1");
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'VERSION_LEIDA'")).isEqualTo("1");
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'HISTORIAL_LEIDO' AND entidad_id = 1"))
        .isEqualTo("1");
  }

  @Test
  void si_la_auditoria_falla_la_lectura_no_entrega_datos() throws Exception {
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());
    String tabla = clinicaA.esquema() + ".auditoria";
    ejecuta("ALTER TABLE " + tabla + " RENAME TO auditoria_apartada");
    try {
      assertThatThrownBy(() -> como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + id)))
          .hasMessageContaining("auditoria");
      assertThatThrownBy(
              () -> como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/1/consultas")))
          .hasMessageContaining("auditoria");
    } finally {
      ejecuta("ALTER TABLE " + tabla + "_apartada RENAME TO auditoria");
    }
  }

  @Test
  void una_consulta_de_otra_clinica_no_existe_y_no_se_audita() throws Exception {
    long enB = abre(clinicaB, 1);
    // En la clínica A el identificador no existe, aunque en la B sí.
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + enB))
        .andExpect(status().isNotFound());
    como(VET1, "veterinario", clinicaA, get(CONSULTAS + "/" + enB + "/versiones"))
        .andExpect(status().isNotFound());
    como(VET1, "veterinario", clinicaA, put(CONSULTAS + "/" + enB), cuerpo(0, "10"))
        .andExpect(status().isNotFound());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + enB + "/cerrar"))
        .andExpect(status().isNotFound());
    como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/3/consultas"))
        .andExpect(status().isNotFound());
    assertThat(cuenta(clinicaA, "auditoria", "accion LIKE '%LEIDA%' OR accion LIKE '%LEIDO%'"))
        .isEqualTo("0");
  }

  @Test
  void el_historial_va_de_la_consulta_mas_reciente_a_la_mas_antigua_y_se_pagina() throws Exception {
    long primera = abre(clinicaA, 1);
    guarda(primera, 0, "12.5").andExpect(status().isOk());
    long segunda = abre(clinicaA, 1);
    abre(clinicaA, 2);
    ejecuta("UPDATE %s.mascota SET activo = false WHERE id = 1".formatted(clinicaA.esquema()));

    como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/1/consultas"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.total").value(2))
        .andExpect(jsonPath("$.data.contenido[0].id").value(segunda))
        .andExpect(jsonPath("$.data.contenido[0].diagnostico").doesNotExist())
        .andExpect(jsonPath("$.data.contenido[1].id").value(primera))
        .andExpect(jsonPath("$.data.contenido[1].motivo").value("Vómito"))
        .andExpect(jsonPath("$.data.contenido[1].diagnostico").value("Gastritis"));
    como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/1/consultas?page=1&size=1"))
        .andExpect(jsonPath("$.data.contenido.length()").value(1))
        .andExpect(jsonPath("$.data.contenido[0].id").value(primera));
    como(VET1, "veterinario", clinicaA, get("/api/v1/mascotas/1/consultas?size=0"))
        .andExpect(status().is(422));
  }

  // ---------- Cerrar ----------

  @Test
  void no_cierra_sin_diagnostico_o_sin_tratamiento_y_sigue_abierta() throws Exception {
    long id = abre(clinicaA, 1);
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().is(422));
    como(
            VET1,
            "veterinario",
            clinicaA,
            put(CONSULTAS + "/" + id),
            "{\"versionBase\": 0, \"diagnosticos\": [\"Gastritis\"]}")
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().is(422));
    assertThat(valor("SELECT estado FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo("ABIERTA");
  }

  @Test
  void cerrar_marca_atendida_la_cita_actualiza_el_peso_y_no_se_repite() throws Exception {
    long cita = cita(clinicaA, VET1, "CONFIRMADA", 1);
    long id = abreConCita(clinicaA, cita);
    guarda(id, 0, "12.5").andExpect(status().isOk());

    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("CERRADA"))
        .andExpect(jsonPath("$.data.numeroVersion").value(1));

    assertThat(estadoCita(clinicaA, cita)).isEqualTo("ATENDIDA");
    assertThat(valor("SELECT peso_kg FROM %s.mascota WHERE id = 1".formatted(clinicaA.esquema())))
        .isEqualTo("12.50");
    assertThat(
            valor("SELECT cerrada_en IS NOT NULL FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo("t");
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'CITA_ATENDIDA'")).isEqualTo("1");
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isConflict());
  }

  @Test
  void si_la_cita_ya_no_se_puede_marcar_atendida_la_consulta_no_se_cierra() throws Exception {
    long cita = cita(clinicaA, VET1, "CONFIRMADA", 1);
    long id = abreConCita(clinicaA, cita);
    guarda(id, 0, "12.5").andExpect(status().isOk());
    ejecuta(
        "UPDATE %s.cita SET estado = 'CANCELADA', cancelada_por = veterinario_id, motivo_cancelacion = 'x'"
                .formatted(clinicaA.esquema())
            + " WHERE id = "
            + cita);

    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isConflict());
    assertThat(valor("SELECT estado FROM %s.consulta".formatted(clinicaA.esquema())))
        .isEqualTo("ABIERTA");
    assertThat(valor("SELECT peso_kg FROM %s.mascota WHERE id = 1".formatted(clinicaA.esquema())))
        .isNull();
  }

  @Test
  void cerrar_una_consulta_sin_cita_no_toca_ninguna_cita() throws Exception {
    long cita = cita(clinicaA, VET1, "CONFIRMADA", 1);
    long id = abre(clinicaA, 1);
    guarda(id, 0, "12.5").andExpect(status().isOk());

    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isOk());
    assertThat(estadoCita(clinicaA, cita)).isEqualTo("CONFIRMADA");
  }

  @Test
  void corregir_una_cerrada_crea_version_y_solo_cambia_la_ficha_si_es_la_mas_reciente()
      throws Exception {
    long antigua = abre(clinicaA, 1);
    guarda(antigua, 0, "10.0").andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + antigua + "/cerrar"))
        .andExpect(status().isOk());
    long reciente = abre(clinicaA, 1);
    guarda(reciente, 0, "12.0").andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + reciente + "/cerrar"))
        .andExpect(status().isOk());
    assertThat(pesoFicha(clinicaA)).isEqualTo("12.00");

    // Corregir la antigua conserva sus versiones y no mueve la ficha.
    como(VET2, "veterinario", clinicaA, put(CONSULTAS + "/" + antigua), cuerpo(1, "11.0"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.estado").value("CERRADA"))
        .andExpect(jsonPath("$.data.numeroVersion").value(2));
    assertThat(pesoFicha(clinicaA)).isEqualTo("12.00");
    assertThat(cuenta(clinicaA, "consulta_version", "consulta_id = " + antigua)).isEqualTo("2");

    // Corregir la más reciente sí cambia la ficha.
    como(VET1, "veterinario", clinicaA, put(CONSULTAS + "/" + reciente), cuerpo(1, "12.8"))
        .andExpect(status().isOk());
    assertThat(pesoFicha(clinicaA)).isEqualTo("12.80");
  }

  // ---------- Receta en PDF ----------

  @Test
  void la_receta_trae_la_clinica_la_mascota_los_medicamentos_y_la_leyenda() throws Exception {
    ejecuta(
        "UPDATE catalogo.clinica SET direccion = 'Av. Juárez 10', telefono_contacto = '5522223333',"
            + " logo = decode('%s', 'hex'), logo_tipo = 'image/png' WHERE id = %d"
                .formatted(logoEnHexadecimal(), clinicaA.id()));
    long id = cerrada(clinicaA);

    var respuesta =
        como(VET1, "veterinario", clinicaA, get(receta(id)))
            .andExpect(status().isOk())
            .andExpect(content().contentType(MediaType.APPLICATION_PDF))
            .andExpect(
                header().string("Content-Disposition", containsString("receta-" + id + ".pdf")))
            .andExpect(header().string("Cache-Control", containsString("no-store")))
            .andReturn()
            .getResponse();

    assertThat(texto(respuesta.getContentAsByteArray()))
        .contains("Clínica A", "Av. Juárez 10", "5522223333", "Luna")
        .contains("Omeprazol", "5 mg", "cada 24 h", "5 días", "En ayunas")
        .contains("Dra. Ana")
        .contains(DateTimeFormatter.ofPattern("dd/MM/yyyy").format(ZonedDateTime.now(ZONA)))
        .contains("sin validez legal")
        .doesNotContain("Gastritis", "Dieta blanda", "Abdomen blando");
    assertThat(new String(respuesta.getContentAsByteArray(), StandardCharsets.ISO_8859_1))
        .contains("/Image");
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'RECETA_DESCARGADA'")).isEqualTo("1");
  }

  @Test
  void la_receta_usa_la_ultima_version() throws Exception {
    long id = cerrada(clinicaA);
    guarda(id, 1, "4.2");
    como(
            VET1,
            "veterinario",
            clinicaA,
            put(CONSULTAS + "/" + id),
            cuerpo(2, "4.2").replace("Omeprazol", "Ranitidina"))
        .andExpect(status().isOk());

    byte[] pdf =
        como(VET1, "veterinario", clinicaA, get(receta(id)))
            .andExpect(status().isOk())
            .andReturn()
            .getResponse()
            .getContentAsByteArray();

    assertThat(texto(pdf)).contains("Ranitidina").doesNotContain("Omeprazol");
  }

  @Test
  void una_consulta_abierta_o_sin_medicamentos_no_tiene_receta() throws Exception {
    long abierta = abre(clinicaA, 1);
    guarda(abierta, 0, "4.2");
    como(VET1, "veterinario", clinicaA, get(receta(abierta)))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false));

    long sinMedicamentos = abre(clinicaA, 2);
    como(
            VET1,
            "veterinario",
            clinicaA,
            put(CONSULTAS + "/" + sinMedicamentos),
            "{\"versionBase\": 0, \"diagnosticos\": [\"Sano\"],"
                + " \"tratamientos\": [\"Ninguno\"]}")
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, post(CONSULTAS + "/" + sinMedicamentos + "/cerrar"))
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinicaA, get(receta(sinMedicamentos)))
        .andExpect(status().is(422))
        .andExpect(jsonPath("$.success").value(false));
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'RECETA_DESCARGADA'")).isEqualTo("0");
  }

  @Test
  void la_receta_de_otra_clinica_no_existe() throws Exception {
    long id = cerrada(clinicaB);

    como(VET1, "veterinario", clinicaA, get(receta(id))).andExpect(status().isNotFound());

    assertThat(cuenta(clinicaA, "auditoria", "accion = 'RECETA_DESCARGADA'")).isEqualTo("0");
    assertThat(cuenta(clinicaB, "auditoria", "accion = 'RECETA_DESCARGADA'")).isEqualTo("0");
  }

  @ParameterizedTest
  @ValueSource(strings = {"clinica_admin", "recepcionista", "cliente", "super_admin"})
  void solo_el_veterinario_descarga_la_receta(String rol) throws Exception {
    long id = cerrada(clinicaA);

    como(UUID.randomUUID(), rol, clinicaA, get(receta(id))).andExpect(status().isForbidden());
    mockMvc.perform(get(receta(id))).andExpect(status().isUnauthorized());
    assertThat(cuenta(clinicaA, "auditoria", "accion = 'RECETA_DESCARGADA'")).isEqualTo("0");
  }

  // ---------- Autorización ----------

  @ParameterizedTest(name = "{0} no escribe en el expediente")
  @ValueSource(strings = {"clinica_admin", "recepcionista", "cliente", "super_admin"})
  void solo_el_veterinario_escribe(String rol) throws Exception {
    long id = abre(clinicaA, 1);
    UUID persona = UUID.randomUUID();
    como(persona, rol, clinicaA, post(CONSULTAS), "{\"mascotaId\": 1}")
        .andExpect(status().isForbidden());
    como(persona, rol, clinicaA, put(CONSULTAS + "/" + id), cuerpo(0, "10"))
        .andExpect(status().isForbidden());
    como(persona, rol, clinicaA, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isForbidden());
    assertThat(cuenta(clinicaA, "consulta", "true")).isEqualTo("1");
    assertThat(cuenta(clinicaA, "consulta_version", "true")).isEqualTo("0");
  }

  @ParameterizedTest(name = "{0} no lee el expediente")
  @ValueSource(strings = {"recepcionista", "cliente", "super_admin"})
  void recepcionista_cliente_y_super_admin_no_leen_datos_clinicos(String rol) throws Exception {
    long id = abre(clinicaA, 1);
    UUID persona = UUID.randomUUID();
    for (String ruta :
        List.of(
            CONSULTAS + "/" + id,
            CONSULTAS + "/" + id + "/versiones",
            CONSULTAS + "/" + id + "/versiones/1",
            "/api/v1/mascotas/1/consultas")) {
      como(persona, rol, clinicaA, get(ruta)).andExpect(status().isForbidden());
    }
    assertThat(cuenta(clinicaA, "auditoria", "accion LIKE '%LEIDA%' OR accion LIKE '%LEIDO%'"))
        .isEqualTo("0");
  }

  @Test
  void sin_token_responde_401_y_no_cambia_nada() throws Exception {
    long id = abre(clinicaA, 1);
    mockMvc.perform(get(CONSULTAS + "/" + id)).andExpect(status().isUnauthorized());
    mockMvc
        .perform(
            post(CONSULTAS).contentType(MediaType.APPLICATION_JSON).content("{\"mascotaId\":1}"))
        .andExpect(status().isUnauthorized());
    mockMvc.perform(get("/api/v1/mascotas/1/consultas")).andExpect(status().isUnauthorized());
    assertThat(cuenta(clinicaA, "consulta", "true")).isEqualTo("1");
  }

  // ---------- Ayudas ----------

  private ResultActions como(
      UUID persona, String rol, ClinicaResponse clinica, MockHttpServletRequestBuilder peticion)
      throws Exception {
    String token = tokens.emitir(persona.toString(), clinica.id(), List.of(rol));
    return mockMvc.perform(peticion.header("Authorization", "Bearer " + token));
  }

  private ResultActions como(
      UUID persona,
      String rol,
      ClinicaResponse clinica,
      MockHttpServletRequestBuilder peticion,
      String cuerpo)
      throws Exception {
    return como(
        persona, rol, clinica, peticion.contentType(MediaType.APPLICATION_JSON).content(cuerpo));
  }

  private long abre(ClinicaResponse clinica, long mascota) throws Exception {
    return idDe(
        como(VET1, "veterinario", clinica, post(CONSULTAS), "{\"mascotaId\": " + mascota + "}"));
  }

  private long abreConCita(ClinicaResponse clinica, long cita) throws Exception {
    return idDe(como(VET1, "veterinario", clinica, post(CONSULTAS), "{\"citaId\": " + cita + "}"));
  }

  private long cerrada(ClinicaResponse clinica) throws Exception {
    long id = abre(clinica, 1);
    como(VET1, "veterinario", clinica, put(CONSULTAS + "/" + id), cuerpo(0, "4.2"))
        .andExpect(status().isOk());
    como(VET1, "veterinario", clinica, post(CONSULTAS + "/" + id + "/cerrar"))
        .andExpect(status().isOk());
    return id;
  }

  private static String receta(long id) {
    return CONSULTAS + "/" + id + "/receta.pdf";
  }

  private static String texto(byte[] pdf) throws IOException {
    PdfReader lector = new PdfReader(pdf);
    try {
      PdfTextExtractor extractor = new PdfTextExtractor(lector);
      StringBuilder texto = new StringBuilder();
      for (int pagina = 1; pagina <= lector.getNumberOfPages(); pagina++) {
        texto.append(extractor.getTextFromPage(pagina)).append(' ');
      }
      return texto.toString().replaceAll("\\s+", " ");
    } finally {
      lector.close();
    }
  }

  private static String logoEnHexadecimal() throws IOException {
    ByteArrayOutputStream salida = new ByteArrayOutputStream();
    ImageIO.write(new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB), "png", salida);
    return HexFormat.of().formatHex(salida.toByteArray());
  }

  private static long idDe(ResultActions respuesta) throws Exception {
    respuesta.andExpect(status().isCreated());
    Number id =
        JsonPath.read(respuesta.andReturn().getResponse().getContentAsString(), "$.data.id");
    return id.longValue();
  }

  private ResultActions guarda(long id, int base, String peso) throws Exception {
    return como(VET1, "veterinario", clinicaA, put(CONSULTAS + "/" + id), cuerpo(base, peso));
  }

  private static String cuerpo(int base, String peso) {
    return COMPLETA.formatted(base, peso);
  }

  private static int estado(ResultActions respuesta) throws Exception {
    return respuesta.andReturn().getResponse().getStatus();
  }

  private static List<Integer> enParalelo(int hilos, java.util.concurrent.Callable<Integer> trabajo)
      throws Exception {
    ExecutorService pool = Executors.newFixedThreadPool(hilos);
    try {
      CountDownLatch salida = new CountDownLatch(1);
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
    } finally {
      pool.shutdownNow();
    }
  }

  private static long cita(ClinicaResponse clinica, UUID vet, String estado, long mascota)
      throws SQLException {
    ZonedDateTime inicio =
        ZonedDateTime.now(ZONA).plusDays(2).withHour(10).withMinute(0).withSecond(0).withNano(0);
    long veterinarioId =
        Long.parseLong(
            valor(
                "SELECT id FROM catalogo.usuario_clinica WHERE keycloak_id = '%s' AND clinica_id = %d AND rol = 'veterinario'"
                    .formatted(vet, clinica.id())));
    // Cada cita en una franja distinta para no chocar con la restricción de empalme.
    long siguiente =
        Long.parseLong(valor("SELECT count(*) FROM %s.cita".formatted(clinica.esquema())));
    inicio = inicio.plusHours(siguiente);
    String columnas = "mascota_id, veterinario_id, consultorio_id, tipo, inicio, fin, estado";
    String valores =
        "%d, %d, 1, 'CONSULTORIO', '%s', '%s', '%s'"
            .formatted(
                mascota,
                veterinarioId,
                inicio.toOffsetDateTime(),
                inicio.plusMinutes(30).toOffsetDateTime(),
                estado);
    if ("CANCELADA".equals(estado)) {
      columnas += ", cancelada_por, motivo_cancelacion";
      valores += ", " + veterinarioId + ", 'Cancelada'";
    }
    return Long.parseLong(
        valor(
            "INSERT INTO %s.cita (%s) VALUES (%s) RETURNING id"
                .formatted(clinica.esquema(), columnas, valores)));
  }

  private static String estadoCita(ClinicaResponse clinica, long cita) throws SQLException {
    return valor("SELECT estado FROM %s.cita WHERE id = %d".formatted(clinica.esquema(), cita));
  }

  private static String pesoFicha(ClinicaResponse clinica) throws SQLException {
    return valor("SELECT peso_kg FROM %s.mascota WHERE id = 1".formatted(clinica.esquema()));
  }

  private static String cuenta(ClinicaResponse clinica, String tabla, String condicion)
      throws SQLException {
    return valor(
        "SELECT count(*) FROM %s.%s WHERE %s".formatted(clinica.esquema(), tabla, condicion));
  }

  private static AltaClinicaRequest alta(String nombre, String correo) {
    return new AltaClinicaRequest(nombre, correo, null, ZONA.getId(), "Ana", correo);
  }

  private static void ejecuta(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement()) {
      s.execute(sql);
    }
  }

  private static String valor(String sql) throws SQLException {
    try (Connection c = POSTGRES.createConnection("");
        Statement s = c.createStatement();
        ResultSet rs = s.executeQuery(sql)) {
      rs.next();
      return rs.getString(1);
    }
  }
}
