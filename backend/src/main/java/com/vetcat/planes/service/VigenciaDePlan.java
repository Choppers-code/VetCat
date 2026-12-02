package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.PagoPlan;
import com.vetcat.catalogo.repository.PagoPlanRepository;
import com.vetcat.planes.PlanesProperties;
import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Vigencia de una clínica, derivada del último pago (PLA-006 y PLA-007).
 *
 * <p>Sin columna que duplicar: la fuente de verdad es {@code max(periodo_hasta)} de {@code
 * catalogo.pago_plan}. Una clínica sin pagos no tiene vigencia y no se suspende sola.
 */
@Service
public class VigenciaDePlan {

  private final PagoPlanRepository pagos;
  private final PlanesProperties propiedades;
  private final Clock reloj;

  public VigenciaDePlan(PagoPlanRepository pagos, PlanesProperties propiedades, Clock reloj) {
    this.pagos = pagos;
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  /** Último día cubierto por un pago, o {@code null} si la clínica nunca pagó. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public LocalDate hasta(long clinicaId) {
    return pagos
        .findTopByClinicaIdOrderByPeriodoHastaDesc(clinicaId)
        .map(PagoPlan::getPeriodoHasta)
        .orElse(null);
  }

  /** Situación de la vigencia hoy: hasta cuándo, cuántos días quedan y si está en gracia. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Situacion situacion(long clinicaId) {
    LocalDate hasta = hasta(clinicaId);
    if (hasta == null) {
      return new Situacion(null, 0, false);
    }
    long dias = ChronoUnit.DAYS.between(LocalDate.now(reloj), hasta);
    boolean enGracia = dias < 0 && -dias <= propiedades.diasDeGracia();
    return new Situacion(hasta, dias, enGracia);
  }

  /**
   * Situación de la vigencia de una clínica.
   *
   * @param hasta último día cubierto; {@code null} si no hay pagos
   * @param diasRestantes días que faltan para el vencimiento; negativo si ya venció
   * @param enGracia vencida, pero dentro de los días de gracia
   */
  public record Situacion(LocalDate hasta, long diasRestantes, boolean enGracia) {

    public boolean hayVigencia() {
      return hasta != null;
    }

    public boolean vencida() {
      return hasta != null && diasRestantes < 0;
    }
  }
}
