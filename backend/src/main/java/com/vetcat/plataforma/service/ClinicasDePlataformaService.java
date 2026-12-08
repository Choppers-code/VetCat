package com.vetcat.plataforma.service;

import com.vetcat.plataforma.dto.ClinicaDePlataformaResponse;
import com.vetcat.plataforma.dto.ClinicaDetalleResponse;
import com.vetcat.plataforma.dto.UsoDelPlanResponse;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.stream.Stream;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lectura de clínicas de la plataforma (CLI-001, CLI-007 y CLI-008): datos administrativos, plan,
 * vigencia y uso, sin nada clínico. El esquema de una clínica lo nombra la base a partir de su id.
 */
@Service
public class ClinicasDePlataformaService {

  private static final String PERSONAL = "('clinica_admin', 'veterinario', 'recepcionista')";

  private static final String LISTADO =
      """
      SELECT c.id, c.nombre, c.estado, c.esquema, c.creada_en,
             p.nombre AS plan,
             (SELECT max(pp.periodo_hasta) FROM catalogo.pago_plan pp
               WHERE pp.clinica_id = c.id) AS vigente_hasta,
             (SELECT count(DISTINCT u.keycloak_id) FROM catalogo.usuario_clinica u
               WHERE u.clinica_id = c.id AND u.estado = 'ACTIVO'
                 AND u.rol IN %s) AS usuarios
      FROM catalogo.clinica c
      LEFT JOIN catalogo.plan p ON p.id = c.plan_id
      ORDER BY c.nombre
      """
          .formatted(PERSONAL);

  private static final String DETALLE =
      """
      SELECT c.id, c.nombre, c.estado, c.esquema, c.creada_en,
             c.correo_contacto, c.telefono_contacto, c.zona_horaria, c.plan_id,
             p.nombre AS plan,
             (SELECT max(pp.periodo_hasta) FROM catalogo.pago_plan pp
               WHERE pp.clinica_id = c.id) AS vigente_hasta,
             (SELECT max(pp.fecha) FROM catalogo.pago_plan pp
               WHERE pp.clinica_id = c.id) AS ultimo_pago,
             (SELECT max(a.creada_en) FROM catalogo.auditoria_plataforma a
               WHERE a.clinica_id = c.id) AS ultima_accion,
             (SELECT count(DISTINCT u.keycloak_id) FROM catalogo.usuario_clinica u
               WHERE u.clinica_id = c.id AND u.estado = 'ACTIVO'
                 AND u.rol IN %s) AS usuarios
      FROM catalogo.clinica c
      LEFT JOIN catalogo.plan p ON p.id = c.plan_id
      WHERE c.id = ?
      """
          .formatted(PERSONAL);

  private final JdbcTemplate jdbc;

  public ClinicasDePlataformaService(JdbcTemplate jdbc) {
    this.jdbc = jdbc;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public List<ClinicaDePlataformaResponse> listar() {
    List<Fila> filas = jdbc.query(LISTADO, (rs, numero) -> fila(rs));
    return filas.stream().map(this::aRespuesta).toList();
  }

  /**
   * Estado operativo de una clínica (CLI-008): estado, plan, vigencia, uso y última actividad.
   *
   * @throws ClinicaNoEncontradaException si la clínica no existe
   */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public ClinicaDetalleResponse detalle(long clinicaId) {
    Detalle fila =
        jdbc.query(DETALLE, (rs, numero) -> detalle(rs), clinicaId).stream()
            .findFirst()
            .orElseThrow(ClinicaNoEncontradaException::new);
    long mascotas = mascotas(fila.esquema());
    return new ClinicaDetalleResponse(
        fila.id(),
        fila.nombre(),
        fila.estado(),
        fila.correoContacto(),
        fila.telefonoContacto(),
        fila.zonaHoraria(),
        fila.plan(),
        fila.vigenteHasta(),
        fila.creadaEn(),
        ultimaActividad(fila),
        fila.usuarios(),
        mascotas,
        limites(fila, mascotas));
  }

  private static Fila fila(ResultSet rs) throws SQLException {
    return new Fila(
        rs.getLong("id"),
        rs.getString("nombre"),
        rs.getString("estado"),
        rs.getString("esquema"),
        rs.getTimestamp("creada_en").toInstant(),
        rs.getString("plan"),
        rs.getObject("vigente_hasta", LocalDate.class),
        rs.getLong("usuarios"));
  }

  private static Detalle detalle(ResultSet rs) throws SQLException {
    return new Detalle(
        rs.getLong("id"),
        rs.getString("nombre"),
        rs.getString("estado"),
        rs.getString("esquema"),
        rs.getString("correo_contacto"),
        rs.getString("telefono_contacto"),
        rs.getString("zona_horaria"),
        rs.getObject("plan_id", Long.class),
        rs.getString("plan"),
        rs.getObject("vigente_hasta", LocalDate.class),
        rs.getTimestamp("creada_en").toInstant(),
        instante(rs, "ultimo_pago"),
        instante(rs, "ultima_accion"),
        rs.getLong("usuarios"));
  }

  private static Instant instante(ResultSet rs, String columna) throws SQLException {
    Timestamp marca = rs.getTimestamp(columna);
    return marca == null ? null : marca.toInstant();
  }

  private ClinicaDePlataformaResponse aRespuesta(Fila fila) {
    return new ClinicaDePlataformaResponse(
        fila.id(),
        fila.nombre(),
        fila.estado(),
        fila.plan(),
        fila.vigenteHasta(),
        fila.creadaEn(),
        fila.usuarios(),
        mascotas(fila.esquema()));
  }

  /** Mascotas activas del esquema de la clínica; las bajas no cuentan. */
  private long mascotas(String esquema) {
    String nombre = esquema.toLowerCase(Locale.ROOT);
    return jdbc.queryForObject(
        "SELECT count(*) FROM " + nombre + ".mascota WHERE activo", Long.class);
  }

  /**
   * Última actividad administrativa conocida: la acción de plataforma, el pago o, si no hay nada,
   * la fecha de alta. Solo interesan las marcas de tiempo.
   */
  private Instant ultimaActividad(Detalle fila) {
    return Stream.of(fila.creadaEn(), fila.ultimoPago(), fila.ultimaAccion())
        .filter(Objects::nonNull)
        .max(Instant::compareTo)
        .orElse(fila.creadaEn());
  }

  /** Uso frente a cada límite del plan; un recurso que el código no sabe medir no se muestra. */
  private List<UsoDelPlanResponse> limites(Detalle fila, long mascotas) {
    if (fila.planId() == null) {
      return List.of();
    }
    return jdbc
        .query(
            "SELECT recurso, maximo FROM catalogo.plan_limite WHERE plan_id = ? ORDER BY recurso",
            (rs, numero) -> {
              String recurso = rs.getString("recurso");
              Long uso = usoDe(recurso, fila, mascotas);
              return uso == null ? null : new UsoDelPlanResponse(recurso, rs.getInt("maximo"), uso);
            },
            fila.planId())
        .stream()
        .filter(Objects::nonNull)
        .toList();
  }

  private Long usoDe(String recurso, Detalle fila, long mascotas) {
    return switch (recurso) {
      case "mascotas" -> mascotas;
      case "usuarios" -> fila.usuarios();
      case "veterinarios" ->
          jdbc.queryForObject(
              "SELECT count(DISTINCT keycloak_id) FROM catalogo.usuario_clinica"
                  + " WHERE clinica_id = ? AND rol = 'veterinario' AND estado = 'ACTIVO'",
              Long.class,
              fila.id());
      default -> null;
    };
  }

  private record Fila(
      long id,
      String nombre,
      String estado,
      String esquema,
      Instant creadaEn,
      String plan,
      LocalDate vigenteHasta,
      long usuarios) {}

  private record Detalle(
      long id,
      String nombre,
      String estado,
      String esquema,
      String correoContacto,
      String telefonoContacto,
      String zonaHoraria,
      Long planId,
      String plan,
      LocalDate vigenteHasta,
      Instant creadaEn,
      Instant ultimoPago,
      Instant ultimaAccion,
      long usuarios) {}
}
