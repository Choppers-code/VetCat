package com.vetcat.inventario.repository;

import com.vetcat.inventario.dto.InventarioDtos.ProductoResponse;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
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

  private int existenciaVigente(long conceptoId) {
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
}
