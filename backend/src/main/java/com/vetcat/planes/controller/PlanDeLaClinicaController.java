package com.vetcat.planes.controller;

import com.vetcat.planes.dto.PlanDeClinicaResponse;
import com.vetcat.planes.service.PlanDeLaClinicaService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Plan de la propia clínica; solo lectura y solo el clinica_admin (PLA-005). */
@RestController
@RequestMapping("/api/v1/clinica/plan")
@PreAuthorize("hasRole('clinica_admin')")
public class PlanDeLaClinicaController {

  private final PlanDeLaClinicaService planes;

  public PlanDeLaClinicaController(PlanDeLaClinicaService planes) {
    this.planes = planes;
  }

  @GetMapping
  public Sobre<PlanDeClinicaResponse> consultar() {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    return Sobre.ok(planes.consultar(clinicaId));
  }
}
