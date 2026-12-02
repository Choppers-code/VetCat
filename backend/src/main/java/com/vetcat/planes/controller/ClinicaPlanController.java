package com.vetcat.planes.controller;

import com.vetcat.planes.dto.AsignarPlanRequest;
import com.vetcat.planes.dto.PlanAsignadoResponse;
import com.vetcat.planes.service.PlanesService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Asigna o cambia el plan de una clínica; solo el super_admin (PLA-002). */
@RestController
@RequestMapping("/api/v1/plataforma/clinicas/{clinicaId}/plan")
@PreAuthorize("hasRole('super_admin')")
public class ClinicaPlanController {

  private final PlanesService planes;

  public ClinicaPlanController(PlanesService planes) {
    this.planes = planes;
  }

  @PutMapping
  public Sobre<PlanAsignadoResponse> asignar(
      @PathVariable long clinicaId,
      @Valid @RequestBody AsignarPlanRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    UUID actor = UUID.fromString(jwt.getSubject());
    return Sobre.ok(planes.asignar(clinicaId, datos.planId(), actor));
  }
}
