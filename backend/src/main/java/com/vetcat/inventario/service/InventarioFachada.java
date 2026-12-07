package com.vetcat.inventario.service;

import com.vetcat.inventario.repository.InventarioRepository;
import com.vetcat.inventario.repository.InventarioRepository.EntradaBloqueada;
import com.vetcat.inventario.repository.InventarioRepository.VentaReferencia;
import com.vetcat.planes.service.VerificadorDePlan;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.TreeMap;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Proyección de existencias para los módulos que consultan el inventario de la clínica. */
@Service
public class InventarioFachada {

  /** Línea de un ticket: producto y cantidad vendida. */
  public record Linea(long conceptoId, int cantidad) {}

  /** Producto controlado con existencia igual o menor a su mínimo (INV-007). */
  public record StockBajo(long productoId, int existencia, int stockMinimo) {}

  private final InventarioRepository inventario;
  private final ConceptoInventario conceptos;
  private final VerificadorDePlan planes;

  public InventarioFachada(
      InventarioRepository inventario, ConceptoInventario conceptos, VerificadorDePlan planes) {
    this.inventario = inventario;
    this.conceptos = conceptos;
    this.planes = planes;
  }

  /** Stock bajo de la clínica, con la misma consulta que lista INV-007. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<StockBajo> stockBajo() {
    return inventario.listarStockBajo().stream()
        .map(
            alerta -> new StockBajo(alerta.productoId(), alerta.existencia(), alerta.stockMinimo()))
        .toList();
  }

  public Optional<Integer> existenciaDeProducto(long clinicaId, long conceptoId) {
    if (conceptos.tipoEnClinica(clinicaId, conceptoId).orElse(null)
        != ConceptoInventario.Tipo.PRODUCTO) {
      return Optional.empty();
    }
    if (!inventario.existeProducto(conceptoId)) {
      return Optional.empty();
    }
    return Optional.of(inventario.existenciaVigente(conceptoId));
  }

  /**
   * Descuenta del stock las líneas de un ticket, por caducidad más próxima, en la transacción de
   * quien llama (INV-003 e INV-004). Sin la función {@code inventario} no hace nada (INV-010).
   *
   * @throws InventarioException si una línea controlada supera la existencia vigente
   */
  @Transactional("tenantTransactionManager")
  public void descontar(long clinicaId, String referencia, List<Linea> lineas, UUID autor) {
    if (!planes.incluyeFuncion(clinicaId, "inventario")) {
      return;
    }
    Map<Long, Integer> pedidas = new TreeMap<>();
    for (Linea linea : lineas) {
      if (linea.cantidad() > 0) {
        pedidas.merge(linea.conceptoId(), linea.cantidad(), Integer::sum);
      }
    }
    // Un solo orden de bloqueo (concepto ascendente) evita interbloqueos entre tickets.
    for (Map.Entry<Long, Integer> pedida : pedidas.entrySet()) {
      descontarProducto(pedida.getKey(), pedida.getValue(), referencia, autor);
    }
  }

  private void descontarProducto(long conceptoId, int cantidad, String referencia, UUID autor) {
    if (!inventario.existeProducto(conceptoId)) {
      return;
    }
    List<EntradaBloqueada> entradas = inventario.bloquearEntradas(conceptoId);
    int disponible = entradas.stream().mapToInt(EntradaBloqueada::restante).sum();
    if (disponible < cantidad) {
      throw new InventarioException(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "No hay existencias suficientes del producto "
              + conceptoId
              + ": disponibles "
              + disponible);
    }
    int pendiente = cantidad;
    for (EntradaBloqueada entrada : entradas) {
      if (pendiente == 0) {
        return;
      }
      int descuento = Math.min(pendiente, entrada.restante());
      if (inventario.descontarEntrada(entrada.id(), descuento) != 1) {
        throw new InventarioException(
            HttpStatus.CONFLICT, "El stock del producto cambió; vuelve a intentarlo");
      }
      pendiente -= descuento;
      inventario.registrarVenta(
          conceptoId,
          entrada.id(),
          descuento,
          inventario.existenciaVigente(conceptoId),
          autor,
          referencia);
    }
  }

  /**
   * Devuelve a sus entradas de origen las ventas de una referencia, una sola vez (INV-005). Sin la
   * función {@code inventario} no hace nada (INV-010).
   */
  @Transactional("tenantTransactionManager")
  public void devolver(long clinicaId, String referencia, UUID autor) {
    // La devolución no depende de que la función siga encendida: si el ticket descontó stock,
    // apagar inventario después no puede dejar el stock perdido (INV-010).
    if (inventario.devolucionExiste(referencia)) {
      return;
    }
    for (VentaReferencia venta : inventario.ventasPorReferencia(referencia)) {
      int cantidad = -venta.cantidad();
      if (inventario.devolverEntrada(venta.entradaId(), cantidad) != 1) {
        throw new InventarioException(
            HttpStatus.CONFLICT, "No se pudo devolver la venta a su entrada de origen");
      }
      inventario.registrarDevolucion(
          venta.conceptoId(),
          venta.entradaId(),
          cantidad,
          inventario.existenciaVigente(venta.conceptoId()),
          autor,
          referencia);
    }
  }
}
