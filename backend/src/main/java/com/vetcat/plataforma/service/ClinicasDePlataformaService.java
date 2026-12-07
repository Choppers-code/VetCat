package com.vetcat.plataforma.service;

import com.vetcat.plataforma.dto.ClinicaDePlataformaResponse;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Listado de clínicas de la plataforma (CLI-001 y CLI-007): datos administrativos, plan, vigencia y
 * uso, sin nada clínico.
 *
 * <p>Los usuarios salen de `catalogo.usuario_clinica`; las mascotas, del esquema de cada clínica,
 * que la base nombra a partir del identificador y nunca llega desde el cliente.
 */
@Service
public class ClinicasDePlataformaService {

  private static final String PERSONAL = "('clinica_admin', 'veterinario', 'recepcionista')";

  private final JdbcTemplate jdbc;

  public ClinicasDePlataformaService(JdbcTemplate jdbc) {
    this.jdbc = jdbc;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public List<ClinicaDePlataformaResponse> listar() {
    List<Fila> filas =
        jdbc.query(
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
                .formatted(PERSONAL),
            (rs, numero) -> fila(rs));
    return filas.stream().map(this::aRespuesta).toList();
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

  private record Fila(
      long id,
      String nombre,
      String estado,
      String esquema,
      Instant creadaEn,
      String plan,
      LocalDate vigenteHasta,
      long usuarios) {}
}
