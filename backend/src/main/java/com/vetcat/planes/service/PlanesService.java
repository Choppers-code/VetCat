package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.entity.Plan;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.PlanRepository;
import com.vetcat.planes.dto.PlanAsignadoResponse;
import com.vetcat.planes.dto.PlanRequest;
import com.vetcat.planes.dto.PlanResponse;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import com.vetcat.plataforma.service.ClinicaNoEncontradaException;
import com.vetcat.plataforma.service.PlanNoDisponibleException;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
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

  /** Crea un plan y lo audita (PLA-001). */
  @Transactional("catalogoTransactionManager")
  public PlanResponse crear(PlanRequest datos, UUID actor) {
    validar(datos, null);
    Plan plan =
        new Plan(
            datos.nombre().strip(),
            opcional(datos.descripcion()),
            activo(datos),
            funciones(datos),
            limites(datos));
    planes.saveAndFlush(plan);
    auditoria.registrar(actor, AccionDePlataforma.ALTA_PLAN, null, "Plan " + plan.getNombre());
    return aRespuesta(plan);
  }

  /** Edita un plan y lo audita; un plan en uso conserva sus clínicas (PLA-001). */
  @Transactional("catalogoTransactionManager")
  public PlanResponse editar(long id, PlanRequest datos, UUID actor) {
    Plan plan = planes.findById(id).orElseThrow(PlanNoDisponibleException::new);
    validar(datos, id);
    plan.editar(
        datos.nombre().strip(),
        opcional(datos.descripcion()),
        activo(datos),
        funciones(datos),
        limites(datos));
    planes.saveAndFlush(plan);
    auditoria.registrar(
        actor, AccionDePlataforma.CAMBIO_PLAN_CATALOGO, null, "Plan " + plan.getNombre());
    return aRespuesta(plan);
  }

  private void validar(PlanRequest datos, Long id) {
    String nombre = datos.nombre().strip();
    planes
        .findByNombreIgnoreCase(nombre)
        .ifPresent(
            otro -> {
              if (id == null || !otro.getId().equals(id)) {
                throw new PlanNombreDuplicadoException(nombre);
              }
            });
    Set<String> funciones = funciones(datos);
    if (!ReglasDePlan.FUNCIONES.containsAll(funciones)) {
      throw new PlanInvalidoException("El plan incluye una función que no existe");
    }
    for (String funcion : funciones) {
      for (String requisito : ReglasDePlan.REQUISITOS.getOrDefault(funcion, Set.of())) {
        if (!funciones.contains(requisito)) {
          throw new PlanInvalidoException("La función " + funcion + " requiere " + requisito);
        }
      }
    }
    Map<String, Integer> limites = limites(datos);
    if (!ReglasDePlan.RECURSOS.containsAll(limites.keySet())) {
      throw new PlanInvalidoException("El plan incluye un recurso de límite que no existe");
    }
    if (limites.values().stream().anyMatch(valor -> valor == null || valor <= 0)) {
      throw new PlanInvalidoException("Los límites deben ser mayores que cero");
    }
  }

  private static boolean activo(PlanRequest datos) {
    return datos.activo() == null || datos.activo();
  }

  private static Set<String> funciones(PlanRequest datos) {
    return datos.funciones() == null ? Set.of() : new HashSet<>(datos.funciones());
  }

  private static Map<String, Integer> limites(PlanRequest datos) {
    return datos.limites() == null ? new HashMap<>() : new HashMap<>(datos.limites());
  }

  private static String opcional(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }

  /**
   * Asigna el plan a una clínica y lo audita.
   *
   * @throws ClinicaNoEncontradaException si la clínica no existe
   * @throws PlanNoDisponibleException si el plan no existe o está inactivo
   */
  @Transactional("catalogoTransactionManager")
  public PlanAsignadoResponse asignar(long clinicaId, long planId, UUID actor) {
    // La fila se bloquea antes de leer: la escritura de la entidad completa incluye estado
    // (Clinica no es @DynamicUpdate) y una baja concurrente no puede quedar revertida. Orden de
    // bloqueo: clinica -> auditoría (esta ruta no escribe pago_plan).
    Clinica clinica =
        clinicas.bloquearPorId(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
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
