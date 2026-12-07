package com.vetcat.inventario.repository;

import com.vetcat.inventario.dto.InventarioDtos.AlertaCaducidadResponse;
import com.vetcat.inventario.dto.InventarioDtos.AlertaStockBajoResponse;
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

  public enum ResultadoRetiro {
    RETIRADA,
    INEXISTENTE,
    NO_CADUCADA
  }

  /** Entrada vigente bloqueada para descontar, con lo que le queda. */
  public record EntradaBloqueada(long id, int restante) {}

  /** Venta de una referencia: entrada de origen, cantidad (negativa) y producto. */
  public record VentaReferencia(long entradaId, int cantidad, long conceptoId) {}

  @PersistenceContext(unitName = "tenant")
  private EntityManager entityManager;

  public List<AlertaStockBajoResponse> listarStockBajo() {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT p.concepto_id,
                       COALESCE(SUM(e.restante) FILTER (
                           WHERE e.fecha_caducidad IS NULL OR e.fecha_caducidad >= CURRENT_DATE
                       ), 0),
                       p.stock_minimo
                FROM inventario_producto p
                LEFT JOIN entrada_inventario e ON e.concepto_id = p.concepto_id
                GROUP BY p.concepto_id
                HAVING COALESCE(SUM(e.restante) FILTER (
                           WHERE e.fecha_caducidad IS NULL OR e.fecha_caducidad >= CURRENT_DATE
                       ), 0) <= p.stock_minimo
                ORDER BY 2, p.concepto_id
                """)
            .getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new AlertaStockBajoResponse(
                    ((Number) fila[0]).longValue(),
                    ((Number) fila[1]).intValue(),
                    ((Number) fila[2]).intValue()))
        .toList();
  }

  public List<AlertaCaducidadResponse> listarCaducidades() {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT concepto_id, id, fecha_caducidad, restante,
                       fecha_caducidad - CURRENT_DATE
                FROM entrada_inventario
                WHERE restante > 0 AND fecha_caducidad <= CURRENT_DATE + 30
                ORDER BY fecha_caducidad, concepto_id, id
                """)
            .getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new AlertaCaducidadResponse(
                    ((Number) fila[0]).longValue(),
                    ((Number) fila[1]).longValue(),
                    fechaLocal(fila[2]),
                    ((Number) fila[3]).intValue(),
                    ((Number) fila[4]).intValue()))
        .toList();
  }

  public ResultadoRetiro retirarCaducada(long entradaId, UUID autor) {
    List<?> productos =
        entityManager
            .createNativeQuery("SELECT concepto_id FROM entrada_inventario WHERE id = :id")
            .setParameter("id", entradaId)
            .getResultList();
    if (productos.isEmpty()) {
      return ResultadoRetiro.INEXISTENTE;
    }
    long conceptoId = ((Number) productos.getFirst()).longValue();
    if (bloquearProducto(conceptoId).isEmpty()) {
      return ResultadoRetiro.INEXISTENTE;
    }

    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT fecha_caducidad, restante, fecha_caducidad < CURRENT_DATE
                FROM entrada_inventario
                WHERE id = :id
                FOR UPDATE
                """)
            .setParameter("id", entradaId)
            .getResultList();
    if (filas.isEmpty()) {
      return ResultadoRetiro.INEXISTENTE;
    }
    Object[] entrada = (Object[]) filas.getFirst();
    int restante = ((Number) entrada[1]).intValue();
    if (!Boolean.TRUE.equals(entrada[2]) || restante == 0) {
      return ResultadoRetiro.NO_CADUCADA;
    }
    entityManager
        .createNativeQuery("UPDATE entrada_inventario SET restante = 0 WHERE id = :id")
        .setParameter("id", entradaId)
        .executeUpdate();
    int saldo = existenciaVigente(conceptoId);
    entityManager
        .createNativeQuery(
            """
            INSERT INTO movimiento_inventario
                (concepto_id, entrada_id, tipo, cantidad, saldo, autor_keycloak_id, motivo)
            VALUES (:concepto, :entrada, 'AJUSTE', :cantidad, :saldo, :autor, 'Retiro por caducidad')
            """)
        .setParameter("concepto", conceptoId)
        .setParameter("entrada", entradaId)
        .setParameter("cantidad", -restante)
        .setParameter("saldo", saldo)
        .setParameter("autor", autor)
        .executeUpdate();
    return ResultadoRetiro.RETIRADA;
  }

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

  private static LocalDate fechaLocal(Object valor) {
    if (valor instanceof java.sql.Date fecha) {
      return fecha.toLocalDate();
    }
    if (valor instanceof LocalDate fecha) {
      return fecha;
    }
    throw new IllegalStateException("Tipo inesperado para fecha_caducidad: " + valor.getClass());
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

  /**
   * Bloquea las entradas vigentes con existencias del producto, por caducidad más próxima
   * (INV-003). El bloqueo serializa dos emisiones simultáneas del mismo producto (INV-004).
   */
  public List<EntradaBloqueada> bloquearEntradas(long conceptoId) {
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
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new EntradaBloqueada(((Number) fila[0]).longValue(), ((Number) fila[1]).intValue()))
        .toList();
  }

  /** Descuenta de una entrada ya bloqueada; 0 filas si ya no le alcanza (INV-004). */
  public int descontarEntrada(long entradaId, int cantidad) {
    return entityManager
        .createNativeQuery(
            "UPDATE entrada_inventario SET restante = restante - :cantidad "
                + "WHERE id = :id AND restante >= :cantidad")
        .setParameter("cantidad", cantidad)
        .setParameter("id", entradaId)
        .executeUpdate();
  }

  /** Devuelve a su entrada de origen sin pasar de lo recibido (INV-005). */
  public int devolverEntrada(long entradaId, int cantidad) {
    return entityManager
        .createNativeQuery(
            "UPDATE entrada_inventario SET restante = restante + :cantidad "
                + "WHERE id = :id AND restante + :cantidad <= cantidad_recibida")
        .setParameter("cantidad", cantidad)
        .setParameter("id", entradaId)
        .executeUpdate();
  }

  /** Movimiento VENTA (cantidad negativa) ligado al ticket que lo originó (INV-003). */
  public void registrarVenta(
      long conceptoId, long entradaId, int cantidad, int saldo, UUID autor, String referencia) {
    registrarMovimiento("VENTA", conceptoId, entradaId, -cantidad, saldo, autor, referencia);
  }

  /** Movimiento DEVOLUCION (cantidad positiva) de un ticket cancelado (INV-005). */
  public void registrarDevolucion(
      long conceptoId, long entradaId, int cantidad, int saldo, UUID autor, String referencia) {
    registrarMovimiento("DEVOLUCION", conceptoId, entradaId, cantidad, saldo, autor, referencia);
  }

  private void registrarMovimiento(
      String tipo,
      long conceptoId,
      long entradaId,
      int cantidad,
      int saldo,
      UUID autor,
      String referencia) {
    entityManager
        .createNativeQuery(
            """
            INSERT INTO movimiento_inventario
                (concepto_id, entrada_id, tipo, cantidad, saldo, autor_keycloak_id, referencia)
            VALUES (:concepto, :entrada, :tipo, :cantidad, :saldo, :autor, :referencia)
            """)
        .setParameter("concepto", conceptoId)
        .setParameter("entrada", entradaId)
        .setParameter("tipo", tipo)
        .setParameter("cantidad", cantidad)
        .setParameter("saldo", saldo)
        .setParameter("autor", autor)
        .setParameter("referencia", referencia)
        .executeUpdate();
  }

  /** Ventas de una referencia, en el orden en que salieron de las entradas (INV-005). */
  public List<VentaReferencia> ventasPorReferencia(String referencia) {
    List<?> filas =
        entityManager
            .createNativeQuery(
                """
                SELECT entrada_id, cantidad, concepto_id
                FROM movimiento_inventario
                WHERE referencia = :referencia AND tipo = 'VENTA' AND entrada_id IS NOT NULL
                ORDER BY id
                """)
            .setParameter("referencia", referencia)
            .getResultList();
    return filas.stream()
        .map(Object[].class::cast)
        .map(
            fila ->
                new VentaReferencia(
                    ((Number) fila[0]).longValue(),
                    ((Number) fila[1]).intValue(),
                    ((Number) fila[2]).longValue()))
        .toList();
  }

  /** Indica si la referencia ya se devolvió: la cancelación no devuelve dos veces (INV-005). */
  public boolean devolucionExiste(String referencia) {
    return Boolean.TRUE.equals(
        entityManager
            .createNativeQuery(
                "SELECT EXISTS (SELECT 1 FROM movimiento_inventario "
                    + "WHERE referencia = :referencia AND tipo = 'DEVOLUCION')")
            .setParameter("referencia", referencia)
            .getSingleResult());
  }

  private boolean descontarExistencias(long conceptoId, long cantidad) {
    long pendiente = cantidad;
    for (EntradaBloqueada entrada : bloquearEntradas(conceptoId)) {
      int descuento = (int) Math.min(pendiente, entrada.restante());
      if (descontarEntrada(entrada.id(), descuento) != 1) {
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
