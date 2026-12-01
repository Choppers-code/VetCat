package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.entity.Plan;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.PlanRepository;
import com.vetcat.planes.dto.PlanAsignadoResponse;
import com.vetcat.planes.dto.PlanResponse;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import com.vetcat.plataforma.service.PlanNoDisponibleException;
import java.util.List;
import java.util.TreeMap;
import java.util.UUID;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Catálogo de planes y asignación a clínicas (PLA-001 y PLA-002). */
@Service
public class PlanesService {

  private final PlanRepository planes;
  private final ClinicaRepository clinicas;
  private final AuditoriaService auditoria;

  public PlanesService(
      PlanRepository planes, ClinicaRepository clinicas, AuditoriaService auditoria) {
    this.planes = planes;
    this.clinicas = clinicas;
    this.auditoria = auditoria;
  }

  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public List<PlanResponse> listar() {
    return planes.findAll(Sort.by(Sort.Direction.ASC, "nombre")).stream()
        .map(PlanesService::aRespuesta)
        .toList();
  }

  private static PlanResponse aRespuesta(Plan plan) {
    return new PlanResponse(
        plan.getId(),
        plan.getNombre(),
        plan.getDescripcion(),
        plan.isActivo(),
        plan.getFunciones().stream().sorted().toList(),
        new TreeMap<>(plan.getLimites()));
  }

  /**
   * Asigna el plan a una clínica y lo audita.
   *
   * @throws ClinicaNoEncontradaException si la clínica no existe
   * @throws PlanNoDisponibleException si el plan no existe o está inactivo
   */
  @Transactional("catalogoTransactionManager")
  public PlanAsignadoResponse asignar(long clinicaId, long planId, UUID actor) {
    Clinica clinica = clinicas.findById(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
    Plan plan =
        planes.findById(planId).filter(Plan::isActivo).orElseThrow(PlanNoDisponibleException::new);
    Long anterior = clinica.getPlanId();
    clinica.setPlanId(plan.getId());
    clinicas.saveAndFlush(clinica);
    String detalle =
        "Plan anterior: "
            + (anterior == null ? "sin plan" : anterior)
            + "; plan nuevo: "
            + plan.getNombre();
    auditoria.registrar(actor, AccionDePlataforma.CAMBIO_PLAN, clinicaId, detalle);
    return new PlanAsignadoResponse(
        clinica.getId(), clinica.getNombre(), plan.getId(), plan.getNombre());
  }
}
