package com.vetcat.planes.service;

import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.LimiteRow;
import com.vetcat.catalogo.repository.PlanRow;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lee el plan de la clínica activa en cada petición y decide funciones y límites (PLA-003 y
 * PLA-004).
 *
 * <p>Sin plan no hay funciones: se falla cerrado. Los límites, en cambio, solo se aplican si el
 * plan los declara; una clínica sin plan no puede tener un máximo conocido.
 */
@Service
public class VerificadorDePlan {

  /** Funciones que dejan de estar disponibles si falta su requisito (PLA-004). */
  private static final Map<String, Set<String>> REQUISITOS =
      Map.of("turno_caja", Set.of("ventas"), "inventario", Set.of("ventas"));

  private final ClinicaRepository clinicas;

  public VerificadorDePlan(ClinicaRepository clinicas) {
    this.clinicas = clinicas;
  }

  /** Plan de la clínica, leído del catálogo en esta petición. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public Optional<PlanDeClinica> planDe(long clinicaId) {
    Optional<PlanRow> fila = clinicas.planDeClinica(clinicaId);
    if (fila.isEmpty()) {
      return Optional.empty();
    }
    PlanRow plan = fila.get();
    Map<String, Integer> limites = new HashMap<>();
    for (LimiteRow limite : clinicas.limitesDePlan(plan.getId())) {
      limites.put(limite.getRecurso(), limite.getMaximo());
    }
    return Optional.of(
        new PlanDeClinica(
            plan.getId(),
            plan.getNombre(),
            Set.copyOf(clinicas.funcionesDePlan(plan.getId())),
            limites));
  }

  /**
   * Exige que el plan incluya la función y los requisitos de esa función.
   *
   * @throws FuncionNoDisponibleException si no hay plan o falta la función o un requisito
   */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public void exigirFuncion(long clinicaId, String funcion) {
    Optional<PlanDeClinica> leido = planDe(clinicaId);
    if (leido.isEmpty()) {
      throw new FuncionNoDisponibleException(funcion, null, null);
    }
    PlanDeClinica plan = leido.get();
    if (!plan.incluye(funcion)) {
      throw new FuncionNoDisponibleException(funcion, plan.nombre(), null);
    }
    for (String requisito : REQUISITOS.getOrDefault(funcion, Set.of())) {
      if (!plan.incluye(requisito)) {
        throw new FuncionNoDisponibleException(funcion, plan.nombre(), requisito);
      }
    }
  }

  /**
   * Exige que el uso actual no haya alcanzado el límite del plan.
   *
   * @throws LimiteDePlanException si el plan limita el recurso y ya se alcanzó
   */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public void exigirLimite(long clinicaId, String recurso, long uso) {
    Optional<PlanDeClinica> leido = planDe(clinicaId);
    if (leido.isEmpty()) {
      return;
    }
    PlanDeClinica plan = leido.get();
    plan.limite(recurso)
        .ifPresent(
            maximo -> {
              if (uso >= maximo) {
                throw new LimiteDePlanException(recurso, maximo, plan.nombre(), uso);
              }
            });
  }

  /** Indica si el plan incluye la función y sus requisitos, sin lanzar excepción. */
  @Transactional(value = "catalogoTransactionManager", readOnly = true)
  public boolean incluyeFuncion(long clinicaId, String funcion) {
    Optional<PlanDeClinica> leido = planDe(clinicaId);
    if (leido.isEmpty()) {
      return false;
    }
    PlanDeClinica plan = leido.get();
    if (!plan.incluye(funcion)) {
      return false;
    }
    for (String requisito : REQUISITOS.getOrDefault(funcion, Set.of())) {
      if (!plan.incluye(requisito)) {
        return false;
      }
    }
    return true;
  }
}
