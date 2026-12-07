package com.vetcat.facturacion.service;

import com.vetcat.facturacion.dto.TurnoResponse;
import com.vetcat.facturacion.entity.TurnoCaja;
import com.vetcat.facturacion.repository.PagoRepository;
import com.vetcat.facturacion.repository.TurnoCajaRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.util.Optional;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Turno de caja y arqueo (FAC-009 y FAC-010). */
@Service
public class TurnosService {

  private final TurnoCajaRepository turnos;
  private final PagoRepository pagos;
  private final Clock reloj;

  public TurnosService(TurnoCajaRepository turnos, PagoRepository pagos, Clock reloj) {
    this.turnos = turnos;
    this.pagos = pagos;
    this.reloj = reloj;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Optional<TurnoResponse> abierto() {
    return turnos.findFirstByCerradoEnIsNull().map(TurnosService::aRespuesta);
  }

  /**
   * Abre el turno con su fondo; solo puede haber uno abierto por clínica.
   *
   * <p>FAC-009 habla de un turno por recepcionista. Se mantiene uno por clínica hasta que la
   * consola tenga varios puestos; cambiarlo pide migración y que el cobro sepa de qué recepcionista
   * es.
   */
  @Transactional("tenantTransactionManager")
  public TurnoResponse abrir(BigDecimal fondo, UUID actor) {
    if (turnos.findFirstByCerradoEnIsNull().isPresent()) {
      throw new TurnoYaAbiertoException();
    }
    TurnoCaja turno = new TurnoCaja(actor, fondo, reloj.instant());
    try {
      turnos.saveAndFlush(turno);
    } catch (DataIntegrityViolationException excepcion) {
      // Dos aperturas simultáneas: una gana y la otra choca con el índice único.
      throw new TurnoYaAbiertoException();
    }
    return aRespuesta(turno);
  }

  /** Cierra el turno: lo esperado es el fondo más los cobros en efectivo del turno. */
  @Transactional("tenantTransactionManager")
  public TurnoResponse cerrar(BigDecimal contado, UUID actor) {
    TurnoCaja turno = turnos.bloquearAbierto().orElseThrow(TurnoCerradoException::new);
    BigDecimal cobrado = pagos.sumaPorTurno(turno.getId());
    BigDecimal esperado = turno.getFondo().add(cobrado);
    turno.cerrar(actor, contado, esperado, reloj.instant());
    return aRespuesta(turno);
  }

  /** Turno por id, cerrado o no, para consultar el arqueo (FAC-010). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public TurnoResponse consultar(long id) {
    return turnos
        .findById(id)
        .map(TurnosService::aRespuesta)
        .orElseThrow(TurnoNoEncontradoException::new);
  }

  private static TurnoResponse aRespuesta(TurnoCaja turno) {
    return new TurnoResponse(
        turno.getId(),
        turno.getAbiertoEn(),
        turno.getFondo(),
        turno.getCerradoEn(),
        turno.getContado(),
        turno.getEsperado(),
        turno.getDiferencia());
  }
}
