package com.vetcat.notificaciones.repository;

import com.vetcat.notificaciones.dto.NotificacionDtos.NotificacionResponse;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

/** Consultas tenant de la bandeja; Hibernate fija el esquema de la clínica activa. */
@Repository
public class NotificacionRepository {

  @PersistenceContext(unitName = "tenant")
  private EntityManager entityManager;

  /**
   * Avisos vigentes del usuario, del más reciente al más antiguo (NOT-005). Con {@code antesDe}
   * continúa después de ese aviso; uno ajeno o inexistente no devuelve nada.
   */
  public List<NotificacionResponse> listar(UUID usuario, Instant desde, int limite, Long antesDe) {
    String despues =
        antesDe == null
            ? ""
            : """
              AND (creada_en, id) < (
                  SELECT n.creada_en, n.id FROM notificacion n
                  WHERE n.id = :antesDe AND n.usuario_keycloak_id = :usuario)
              """;
    var consulta =
        entityManager
            .createNativeQuery(
                """
                SELECT id, tipo, titulo, texto, referencia_tipo, referencia_id, leida_en, creada_en
                FROM notificacion
                WHERE usuario_keycloak_id = :usuario AND creada_en >= :desde
                """
                    + despues
                    + " ORDER BY creada_en DESC, id DESC LIMIT :limite")
            .setParameter("usuario", usuario)
            .setParameter("desde", desde)
            .setParameter("limite", limite);
    if (antesDe != null) {
      consulta.setParameter("antesDe", antesDe);
    }
    List<?> filas = consulta.getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(NotificacionRepository::aRespuesta)
        .toList();
  }

  public long contarNoLeidas(UUID usuario, Instant desde) {
    Number total =
        (Number)
            entityManager
                .createNativeQuery(
                    """
                    SELECT count(*) FROM notificacion
                    WHERE usuario_keycloak_id = :usuario AND creada_en >= :desde
                      AND leida_en IS NULL
                    """)
                .setParameter("usuario", usuario)
                .setParameter("desde", desde)
                .getSingleResult();
    return total.longValue();
  }

  /**
   * Idempotente: si ya estaba leída conserva su fecha. Aplica la misma ventana de retención que el
   * listado: un aviso vencido no se puede marcar.
   */
  public boolean marcarLeida(long id, UUID usuario, Instant desde, Instant ahora) {
    return entityManager
            .createNativeQuery(
                """
                UPDATE notificacion SET leida_en = COALESCE(leida_en, :ahora)
                WHERE id = :id AND usuario_keycloak_id = :usuario AND creada_en >= :desde
                """)
            .setParameter("ahora", ahora)
            .setParameter("desde", desde)
            .setParameter("id", id)
            .setParameter("usuario", usuario)
            .executeUpdate()
        == 1;
  }

  public int marcarTodasLeidas(UUID usuario, Instant desde, Instant ahora) {
    return entityManager
        .createNativeQuery(
            """
            UPDATE notificacion SET leida_en = :ahora
            WHERE usuario_keycloak_id = :usuario AND creada_en >= :desde AND leida_en IS NULL
            """)
        .setParameter("ahora", ahora)
        .setParameter("desde", desde)
        .setParameter("usuario", usuario)
        .executeUpdate();
  }

  /**
   * Inserta el aviso si no existe otro del mismo usuario con la misma clave (NOT-007). La
   * deduplicación la garantiza el índice único parcial, no una consulta previa que podría perder
   * una carrera entre reintentos.
   *
   * @return true si se insertó; false si un reintento o un evento duplicado ya lo había creado
   */
  public boolean crearSiFalta(
      UUID usuario,
      String tipo,
      String titulo,
      String texto,
      String referenciaTipo,
      long referenciaId,
      String claveDedupe) {
    return entityManager
            .createNativeQuery(
                """
                INSERT INTO notificacion (usuario_keycloak_id, tipo, titulo, texto,
                    referencia_tipo, referencia_id, clave_dedupe)
                VALUES (:usuario, :tipo, :titulo, :texto, :referenciaTipo, :referenciaId, :clave)
                ON CONFLICT (usuario_keycloak_id, clave_dedupe)
                    WHERE clave_dedupe IS NOT NULL DO NOTHING
                """)
            .setParameter("usuario", usuario)
            .setParameter("tipo", tipo)
            .setParameter("titulo", titulo)
            .setParameter("texto", texto)
            .setParameter("referenciaTipo", referenciaTipo)
            .setParameter("referenciaId", referenciaId)
            .setParameter("clave", claveDedupe)
            .executeUpdate()
        == 1;
  }

  /**
   * Limpieza de retención del tenant en curso (NOT-006); la transacción la abre quien fija el
   * tenant.
   */
  @Transactional("tenantTransactionManager")
  public int eliminarVencidas(Instant limite) {
    return entityManager
        .createNativeQuery("DELETE FROM notificacion WHERE creada_en < :limite")
        .setParameter("limite", limite)
        .executeUpdate();
  }

  private static NotificacionResponse aRespuesta(Object[] fila) {
    return new NotificacionResponse(
        ((Number) fila[0]).longValue(),
        (String) fila[1],
        (String) fila[2],
        (String) fila[3],
        (String) fila[4],
        fila[5] == null ? null : ((Number) fila[5]).longValue(),
        fila[6] != null,
        instante(fila[7]));
  }

  private static Instant instante(Object valor) {
    return switch (valor) {
      case OffsetDateTime fecha -> fecha.toInstant();
      case Timestamp fecha -> fecha.toInstant();
      case Instant fecha -> fecha;
      case null, default -> throw new IllegalStateException("Fecha inesperada: " + valor);
    };
  }
}
