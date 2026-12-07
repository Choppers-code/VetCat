package com.vetcat.reportes.service;

import com.vetcat.reportes.dto.ReporteVacunasResponse;
import com.vetcat.reportes.dto.ReporteVacunasResponse.DosisPorVacunaResponse;
import com.vetcat.vacunas.service.VacunacionFachada;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reporte de vacunas aplicadas por vacuna (REP-003).
 *
 * <p>Se calcula al pedirlo, sin copias (FR-007). La fecha de aplicación ya es local de la clínica,
 * así que el rango se compara directamente; solo cuenta aplicaciones vigentes de la clínica del
 * token.
 */
@Service
public class ReporteVacunasService {

  static final int MAXIMO_DIAS = 366;

  private final VacunacionFachada vacunacion;

  public ReporteVacunasService(VacunacionFachada vacunacion) {
    this.vacunacion = vacunacion;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ReporteVacunasResponse vacunas(LocalDate desde, LocalDate hasta) {
    if (desde == null || hasta == null) {
      throw new RangoDeReporteInvalidoException("Indica el inicio y el fin del rango");
    }
    if (hasta.isBefore(desde)) {
      throw new RangoDeReporteInvalidoException("El rango debe terminar después de iniciar");
    }
    if (ChronoUnit.DAYS.between(desde, hasta) > MAXIMO_DIAS) {
      throw new RangoDeReporteInvalidoException("El rango no puede pasar de 366 días");
    }
    return new ReporteVacunasResponse(
        desde,
        hasta,
        vacunacion.dosisPorVacuna(desde, hasta).stream()
            .map(
                dosis ->
                    new DosisPorVacunaResponse(dosis.vacunaId(), dosis.nombre(), dosis.dosis()))
            .toList());
  }
}
