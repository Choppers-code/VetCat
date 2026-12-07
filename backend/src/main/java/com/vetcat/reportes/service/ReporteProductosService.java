package com.vetcat.reportes.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.facturacion.service.VentasFachada;
import com.vetcat.inventario.service.InventarioFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.reportes.dto.ReporteProductosResponse;
import com.vetcat.reportes.dto.ReporteProductosResponse.ProductoVendidoResponse;
import com.vetcat.reportes.dto.ReporteProductosResponse.StockBajoResponse;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reporte de productos más vendidos y stock bajo (REP-004).
 *
 * <p>Exige las funciones {@code reportes} (interceptor), {@code ventas} e {@code inventario} (este
 * servicio); el rango se interpreta en la zona de la clínica. Solo cuenta productos de tickets
 * pagados, por la fecha de emisión, igual que el reporte de ventas.
 */
@Service
public class ReporteProductosService {

  static final int MAXIMO_DIAS = 366;

  private final VentasFachada ventas;
  private final InventarioFachada inventario;
  private final CatalogoFachada catalogo;
  private final VerificadorDePlan planes;

  public ReporteProductosService(
      VentasFachada ventas,
      InventarioFachada inventario,
      CatalogoFachada catalogo,
      VerificadorDePlan planes) {
    this.ventas = ventas;
    this.inventario = inventario;
    this.catalogo = catalogo;
    this.planes = planes;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ReporteProductosResponse productos(long clinicaId, LocalDate desde, LocalDate hasta) {
    if (desde == null || hasta == null) {
      throw new RangoDeReporteInvalidoException("Indica el inicio y el fin del rango");
    }
    if (hasta.isBefore(desde)) {
      throw new RangoDeReporteInvalidoException("El rango debe terminar después de iniciar");
    }
    if (ChronoUnit.DAYS.between(desde, hasta) > MAXIMO_DIAS) {
      throw new RangoDeReporteInvalidoException("El rango no puede pasar de 366 días");
    }
    // inventario exige ventas (ReglasDePlan), así que esta comprobación cubre REP-004.
    planes.exigirFuncion(clinicaId, "inventario");
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(
                () -> new RangoDeReporteInvalidoException("La clínica no está disponible"));
    Instant inicio = desde.atStartOfDay(zona).toInstant();
    Instant fin = hasta.plusDays(1).atStartOfDay(zona).toInstant();

    return new ReporteProductosResponse(
        desde,
        hasta,
        ventas.productosMasVendidos(inicio, fin).stream()
            .map(
                producto ->
                    new ProductoVendidoResponse(
                        producto.productoId(), producto.nombre(), producto.cantidad()))
            .toList(),
        inventario.stockBajo().stream()
            .map(
                producto ->
                    new StockBajoResponse(
                        producto.productoId(), producto.existencia(), producto.stockMinimo()))
            .toList());
  }
}
