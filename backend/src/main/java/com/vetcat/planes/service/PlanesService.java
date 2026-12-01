package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Plan;
import com.vetcat.catalogo.repository.PlanRepository;
import com.vetcat.planes.dto.PlanResponse;
import java.util.List;
import java.util.TreeMap;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Lectura del catálogo de planes para la plataforma (PLA-001). */
@Service
public class PlanesService {

  private final PlanRepository planes;

  public PlanesService(PlanRepository planes) {
    this.planes = planes;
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
}
