package com.vetcat.reportes.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.service.CitasFachada;
import com.vetcat.reportes.dto.ReporteCitasResponse;
import com.vetcat.reportes.dto.ReporteCitasResponse.ConteoPorEstadoResponse;
import com.vetcat.reportes.dto.ReporteCitasResponse.ConteoPorVeterinarioResponse;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reporte de citas por estado y por veterinario (REP-001).
 *
 * <p>Se calcula al pedirlo, sin copias (FR-007). El rango se interpreta en la zona de la clínica,
 * que es lo que hace que una cita de las 23:30 cuente en su día y no en el siguiente.
 */
@Service
public class ReporteCitasService {

  /** Máximo del rango, en días; fuera de él, 422 (FR-003). */
  static final int MAXIMO_DIAS = 366;

  private static final List<String> ESTADOS =
      List.of("PENDIENTE", "CONFIRMADA", "ATENDIDA", "NO_ASISTIO", "CANCELADA");

  private final CitasFachada citas;
  private final CatalogoFachada catalogo;

  public ReporteCitasService(CitasFachada citas, CatalogoFachada catalogo) {
    this.citas = citas;
    this.catalogo = catalogo;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ReporteCitasResponse citas(
      long clinicaId, LocalDate desde, LocalDate hasta, Long veterinarioId) {
    if (desde == null || hasta == null) {
      throw new RangoDeReporteInvalidoException("Indica el inicio y el fin del rango");
    }
    if (hasta.isBefore(desde)) {
      throw new RangoDeReporteInvalidoException("El rango debe terminar después de iniciar");
    }
    if (ChronoUnit.DAYS.between(desde, hasta) > MAXIMO_DIAS) {
      throw new RangoDeReporteInvalidoException("El rango no puede pasar de 366 días");
    }

    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(
                () -> new RangoDeReporteInvalidoException("La clínica no está disponible"));
    Instant inicio = desde.atStartOfDay(zona).toInstant();
    Instant fin = hasta.plusDays(1).atStartOfDay(zona).toInstant();

    Map<String, Long> porEstado = citas.conteosPorEstado(inicio, fin, veterinarioId);
    Map<Long, Long> porVeterinario = citas.conteosPorVeterinario(inicio, fin, veterinarioId);
    long total = porEstado.values().stream().mapToLong(Long::longValue).sum();

    List<ConteoPorEstadoResponse> estados = new ArrayList<>();
    for (String estado : ESTADOS) {
      long conteo = porEstado.getOrDefault(estado, 0L);
      estados.add(new ConteoPorEstadoResponse(estado, conteo, porcentaje(conteo, total)));
    }

    List<ConteoPorVeterinarioResponse> veterinarios =
        porVeterinario.entrySet().stream()
            .map(fila -> new ConteoPorVeterinarioResponse(fila.getKey(), fila.getValue()))
            .toList();

    return new ReporteCitasResponse(desde, hasta, total, estados, veterinarios);
  }

  private static double porcentaje(long conteo, long total) {
    if (total == 0) {
      return 0.0;
    }
    return Math.round(conteo * 10_000.0 / total) / 100.0;
  }
}
