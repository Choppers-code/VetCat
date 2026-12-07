package com.vetcat.reportes.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.facturacion.service.VentasFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.reportes.dto.ReporteVentasResponse;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reporte de ventas pagadas por día (REP-002).
 *
 * <p>Exige la función {@code reportes} (la comprueba el interceptor) y {@code ventas} (la comprueba
 * este servicio); el rango se interpreta en la zona de la clínica.
 */
@Service
public class ReporteVentasService {

  static final int MAXIMO_DIAS = 366;

  private final VentasFachada ventas;
  private final CatalogoFachada catalogo;
  private final VerificadorDePlan planes;

  public ReporteVentasService(
      VentasFachada ventas, CatalogoFachada catalogo, VerificadorDePlan planes) {
    this.ventas = ventas;
    this.catalogo = catalogo;
    this.planes = planes;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ReporteVentasResponse ventas(long clinicaId, LocalDate desde, LocalDate hasta) {
    if (desde == null || hasta == null) {
      throw new RangoDeReporteInvalidoException("Indica el inicio y el fin del rango");
    }
    if (hasta.isBefore(desde)) {
      throw new RangoDeReporteInvalidoException("El rango debe terminar después de iniciar");
    }
    if (ChronoUnit.DAYS.between(desde, hasta) > MAXIMO_DIAS) {
      throw new RangoDeReporteInvalidoException("El rango no puede pasar de 366 días");
    }
    planes.exigirFuncion(clinicaId, "ventas");
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(
                () -> new RangoDeReporteInvalidoException("La clínica no está disponible"));
    Instant inicio = desde.atStartOfDay(zona).toInstant();
    Instant fin = hasta.plusDays(1).atStartOfDay(zona).toInstant();

    List<VentasFachada.VentaDia> dias = ventas.porDia(inicio, fin, zona);
    long tickets = dias.stream().mapToLong(VentasFachada.VentaDia::tickets).sum();
    BigDecimal total =
        dias.stream().map(VentasFachada.VentaDia::total).reduce(BigDecimal.ZERO, BigDecimal::add);
    return new ReporteVentasResponse(
        desde,
        hasta,
        tickets,
        total,
        dias.stream()
            .map(d -> new ReporteVentasResponse.VentaDiaResponse(d.dia(), d.tickets(), d.total()))
            .toList());
  }
}
