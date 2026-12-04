package com.vetcat.inventario.repository;

import com.vetcat.inventario.dto.InventarioDtos.MovimientoResponse;
import com.vetcat.inventario.dto.InventarioDtos.ProductoResponse;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Repository;

/** Consultas tenant de inventario; Hibernate fija el esquema de la clínica activa. */
@Repository
public class InventarioRepository {

  @PersistenceContext(unitName = "tenant")
  private EntityManager entityManager;

  public List<ProductoResponse> listarProductos() {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT p.concepto_id, p.unidad, p.stock_minimo, p.tiene_caducidad,
                       COALESCE(SUM(e.restante) FILTER (
                           WHERE e.fecha_caducidad IS NULL OR e.fecha_caducidad >= CURRENT_DATE
                       ), 0)
                FROM inventario_producto p
                LEFT JOIN entrada_inventario e ON e.concepto_id = p.concepto_id
                GROUP BY p.concepto_id
                ORDER BY p.concepto_id
                """)
            .getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new ProductoResponse(
                    ((Number) fila[0]).longValue(),
                    (String) fila[1],
                    ((Number) fila[2]).intValue(),
                    (Boolean) fila[3],
                    ((Number) fila[4]).intValue()))
        .toList();
  }

  public int configurar(long conceptoId, String unidad, int minimo, boolean tieneCaducidad) {
    return entityManager
        .createNativeQuery(
            """
            INSERT INTO inventario_producto (concepto_id, unidad, stock_minimo, tiene_caducidad)
            VALUES (:id, :unidad, :minimo, :caduca)
            ON CONFLICT (concepto_id) DO UPDATE
            SET unidad = EXCLUDED.unidad, stock_minimo = EXCLUDED.stock_minimo,
                tiene_caducidad = EXCLUDED.tiene_caducidad
            WHERE inventario_producto.unidad = EXCLUDED.unidad
               OR NOT EXISTS (
                   SELECT 1 FROM movimiento_inventario m
                   WHERE m.concepto_id = inventario_producto.concepto_id
               )
            """)
        .setParameter("id", conceptoId)
        .setParameter("unidad", unidad)
        .setParameter("minimo", minimo)
        .setParameter("caduca", tieneCaducidad)
        .executeUpdate();
  }

  public Optional<Boolean> bloquearProducto(long conceptoId) {
    List<?> filas =
        entityManager
            .createNativeQuery(
                "SELECT tiene_caducidad FROM inventario_producto WHERE concepto_id = :id FOR UPDATE")
            .setParameter("id", conceptoId)
            .getResultList();
    return filas.isEmpty() ? Optional.empty() : Optional.of((Boolean) filas.getFirst());
  }

  public void registrarEntrada(
      long conceptoId, LocalDate caducidad, int cantidad, java.util.UUID autor) {
    Number entradaId =
        (Number)
            entityManager
                .createNativeQuery(
                    """
                    INSERT INTO entrada_inventario
                        (concepto_id, fecha_caducidad, cantidad_recibida, restante, registrada_por)
                    VALUES (:concepto, CAST(:caducidad AS date), :cantidad, :cantidad, :autor)
                    RETURNING id
                    """)
                .setParameter("concepto", conceptoId)
                .setParameter("caducidad", caducidad)
                .setParameter("cantidad", cantidad)
                .setParameter("autor", autor)
                .getSingleResult();
    int saldo = existenciaVigente(conceptoId);
    entityManager
        .createNativeQuery(
            """
            INSERT INTO movimiento_inventario
                (concepto_id, entrada_id, tipo, cantidad, saldo, autor_keycloak_id)
            VALUES (:concepto, :entrada, 'ENTRADA', :cantidad, :saldo, :autor)
            """)
        .setParameter("concepto", conceptoId)
        .setParameter("entrada", entradaId.longValue())
        .setParameter("cantidad", cantidad)
        .setParameter("saldo", saldo)
        .setParameter("autor", autor)
        .executeUpdate();
  }

  public boolean existeProducto(long conceptoId) {
    return Boolean.TRUE.equals(
        entityManager
            .createNativeQuery(
                "SELECT EXISTS (SELECT 1 FROM inventario_producto WHERE concepto_id = :id)")
            .setParameter("id", conceptoId)
            .getSingleResult());
  }

  public List<MovimientoResponse> listarMovimientos(long conceptoId) {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT id, concepto_id, entrada_id, tipo, cantidad, saldo,
                       autor_keycloak_id, ocurrido_en, motivo
                FROM movimiento_inventario
                WHERE concepto_id = :id
                ORDER BY ocurrido_en DESC, id DESC
                """)
            .setParameter("id", conceptoId)
            .getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new MovimientoResponse(
                    ((Number) fila[0]).longValue(),
                    ((Number) fila[1]).longValue(),
                    fila[2] == null ? null : ((Number) fila[2]).longValue(),
                    (String) fila[3],
                    ((Number) fila[4]).intValue(),
                    ((Number) fila[5]).intValue(),
                    (UUID) fila[6],
                    ocurridoEn(fila[7]),
                    (String) fila[8]))
        .toList();
  }

  private static OffsetDateTime ocurridoEn(Object valor) {
    if (valor instanceof OffsetDateTime fecha) {
      return fecha;
    }
    if (valor instanceof Timestamp fecha) {
      return fecha.toInstant().atOffset(ZoneOffset.UTC);
    }
    if (valor instanceof Instant fecha) {
      return fecha.atOffset(ZoneOffset.UTC);
    }
    throw new IllegalStateException("Tipo inesperado para ocurrido_en: " + valor.getClass());
  }

  public int existenciaVigente(long conceptoId) {
    Number existencia =
        (Number)
            entityManager
                .createNativeQuery(
                    """
                    SELECT COALESCE(SUM(restante), 0) FROM entrada_inventario
                    WHERE concepto_id = :id
                      AND (fecha_caducidad IS NULL OR fecha_caducidad >= CURRENT_DATE)
                    """)
                .setParameter("id", conceptoId)
                .getSingleResult();
    return existencia.intValue();
  }

  public boolean ajustar(long conceptoId, int cantidad, String motivo, UUID autor, int saldo) {
    Long entradaId = null;
    if (cantidad > 0) {
      Number nuevaEntrada =
          (Number)
              entityManager
                  .createNativeQuery(
                      """
                              INSERT INTO entrada_inventario
                                  (concepto_id, fecha_caducidad, cantidad_recibida, restante, registrada_por)
                              VALUES (:concepto, NULL, :cantidad, :cantidad, :autor)
                              RETURNING id
                              """)
                  .setParameter("concepto", conceptoId)
                  .setParameter("cantidad", cantidad)
                  .setParameter("autor", autor)
                  .getSingleResult();
      entradaId = nuevaEntrada.longValue();
    } else if (!descontarExistencias(conceptoId, -(long) cantidad)) {
      return false;
    }

    entityManager
        .createNativeQuery(
            """
                    INSERT INTO movimiento_inventario
                        (concepto_id, entrada_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)
                    VALUES (:concepto, CAST(:entrada AS bigint), 'AJUSTE', :cantidad, :saldo, :autor, :motivo)
                    """)
        .setParameter("concepto", conceptoId)
        .setParameter("entrada", entradaId)
        .setParameter("cantidad", cantidad)
        .setParameter("saldo", saldo)
        .setParameter("autor", autor)
        .setParameter("motivo", motivo)
        .executeUpdate();
    return true;
  }

  private boolean descontarExistencias(long conceptoId, long cantidad) {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                        SELECT id, restante FROM entrada_inventario
                        WHERE concepto_id = :id AND restante > 0
                          AND (fecha_caducidad IS NULL OR fecha_caducidad >= CURRENT_DATE)
                        ORDER BY fecha_caducidad NULLS LAST, registrada_en, id
                        FOR UPDATE
                        """)
            .setParameter("id", conceptoId)
            .getResultList();
    long pendiente = cantidad;
    for (Object[] fila : filas.stream().map(Object[].class::cast).toList()) {
      int restante = ((Number) fila[1]).intValue();
      int descuento = (int) Math.min(pendiente, restante);
      int actualizados =
          entityManager
              .createNativeQuery(
                  "UPDATE entrada_inventario SET restante = restante - :cantidad "
                      + "WHERE id = :id AND restante >= :cantidad")
              .setParameter("cantidad", descuento)
              .setParameter("id", ((Number) fila[0]).longValue())
              .executeUpdate();
      if (actualizados != 1) {
        return false;
      }
      pendiente -= descuento;
      if (pendiente == 0) {
        return true;
      }
    }
    return false;
  }
}
