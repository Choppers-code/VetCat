package com.vetcat.reportes.dto;

import java.time.LocalDate;
import java.util.List;

/** Productos más vendidos y stock bajo de la clínica en un rango (REP-004). */
public record ReporteProductosResponse(
    LocalDate desde,
    LocalDate hasta,
    List<ProductoVendidoResponse> masVendidos,
    List<StockBajoResponse> stockBajo) {

  /** Producto y cantidad vendida en el rango, sin servicios. */
  public record ProductoVendidoResponse(long productoId, String nombre, long cantidadVendida) {}

  /** Producto controlado con existencia igual o menor a su mínimo (INV-007). */
  public record StockBajoResponse(long productoId, int existencia, int stockMinimo) {}
}
