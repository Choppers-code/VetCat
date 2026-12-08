package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.entity.PagoPlan;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.PagoPlanRepository;
import com.vetcat.planes.dto.PagoPlanRequest;
import com.vetcat.planes.dto.PagoPlanResponse;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Registro de pagos manuales y vigencia derivada del último pago (PLA-006).
 *
 * <p>Si el pago llega antes del vencimiento, el nuevo periodo se suma al anterior. Un pago sobre
 * una clínica suspendida la reactiva. Una clínica dada de baja no se reactiva con un pago: la baja
 * es terminal y el pago se rechaza (PLA-006 y ADR-0007).
 */
@Service
public class PagoPlanService {

  private final ClinicaRepository clinicas;
  private final PagoPlanRepository pagos;
  private final AuditoriaService auditoria;
  private final Clock reloj;

  public PagoPlanService(
      ClinicaRepository clinicas,
      PagoPlanRepository pagos,
      AuditoriaService auditoria,
      Clock reloj) {
    this.clinicas = clinicas;
    this.pagos = pagos;
    this.auditoria = auditoria;
    this.reloj = reloj;
  }

  @Transactional("catalogoTransactionManager")
  public PagoPlanResponse registrar(long clinicaId, PagoPlanRequest datos, UUID actor) {
    // La fila se bloquea antes de leer el estado: baja, pago y suspensión programada se
    // serializan sobre ella. Orden de bloqueo: clinica -> pago_plan -> auditoría.
    Clinica clinica =
        clinicas.bloquearPorId(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
    if (!datos.periodoHasta().isAfter(datos.periodoDesde())) {
      throw new PagoPlanInvalidoException("El periodo debe terminar después de empezar");
    }

    PagoPlan ultimo = pagos.findTopByClinicaIdOrderByPeriodoHastaDesc(clinicaId).orElse(null);
    LocalDate inicio =
        ultimo != null && ultimo.getPeriodoHasta().isAfter(datos.periodoDesde())
            ? ultimo.getPeriodoHasta()
            : datos.periodoDesde();
    long dias = ChronoUnit.DAYS.between(datos.periodoDesde(), datos.periodoHasta());
    LocalDate fin = inicio.plusDays(dias);

    if ("BAJA".equals(clinica.getEstado())) {
      throw new PagoPlanInvalidoException("La clínica está dada de baja; un pago no la reactiva");
    }

    boolean reactivada = "SUSPENDIDA".equals(clinica.getEstado());
    if (reactivada) {
      clinica.setEstado("ACTIVA");
      clinicas.saveAndFlush(clinica);
    }

    PagoPlan pago =
        new PagoPlan(clinicaId, reloj.instant(), datos.monto(), inicio, fin, actor.toString());
    pagos.saveAndFlush(pago);
    auditoria.registrar(
        actor,
        AccionDePlataforma.PAGO_REGISTRADO,
        clinicaId,
        "Pago de " + datos.monto() + " hasta " + fin);

    return new PagoPlanResponse(clinicaId, datos.monto(), inicio, fin, fin, reactivada);
  }
}
