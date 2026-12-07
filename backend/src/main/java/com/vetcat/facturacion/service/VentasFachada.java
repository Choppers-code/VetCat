package com.vetcat.facturacion.service;

import com.vetcat.facturacion.repository.TicketRepository;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Puerta de facturación para reportes: ventas pagadas por día (REP-002). */
@Service
public class VentasFachada {

  /** Ventas de un día en la zona de la clínica. */
  public record VentaDia(LocalDate dia, long tickets, BigDecimal total) {}

  /** Producto vendido en el rango, con su nombre y la cantidad total. */
  public record ProductoVendido(long productoId, String nombre, long cantidad) {}

  private final TicketRepository tickets;

  public VentasFachada(TicketRepository tickets) {
    this.tickets = tickets;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<VentaDia> porDia(Instant inicio, Instant fin, ZoneId zona) {
    return tickets.ventasPorDia(inicio, fin, zona.getId()).stream()
        .map(
            fila ->
                new VentaDia(dia(fila[0]), ((Number) fila[1]).longValue(), (BigDecimal) fila[2]))
        .toList();
  }

  /** Productos vendidos en el rango, de más a menos vendidos (REP-004). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<ProductoVendido> productosMasVendidos(Instant inicio, Instant fin) {
    return tickets.productosVendidos(inicio, fin).stream()
        .map(
            fila ->
                new ProductoVendido(
                    ((Number) fila[0]).longValue(),
                    (String) fila[1],
                    ((Number) fila[2]).longValue()))
        .toList();
  }

  private static LocalDate dia(Object valor) {
    if (valor instanceof java.sql.Date fecha) {
      return fecha.toLocalDate();
    }
    if (valor instanceof LocalDate fecha) {
      return fecha;
    }
    return LocalDate.parse(valor.toString());
  }
}
