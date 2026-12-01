package com.vetcat.planes.controller;

import com.vetcat.planes.dto.PlanResponse;
import com.vetcat.planes.service.PlanesService;
import com.vetcat.shared.Sobre;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Catálogo de planes de la plataforma; solo lo ve el super_admin (PLA-001). */
@RestController
@RequestMapping("/api/v1/plataforma/planes")
@PreAuthorize("hasRole('super_admin')")
public class PlanController {

  private final PlanesService planes;

  public PlanController(PlanesService planes) {
    this.planes = planes;
  }

  @GetMapping
  public Sobre<List<PlanResponse>> listar() {
    return Sobre.ok(planes.listar());
  }
}
