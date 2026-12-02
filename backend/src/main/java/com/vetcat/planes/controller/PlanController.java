package com.vetcat.planes.controller;

import com.vetcat.planes.dto.PlanRequest;
import com.vetcat.planes.dto.PlanResponse;
import com.vetcat.planes.service.PlanesService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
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

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<PlanResponse> crear(
      @Valid @RequestBody PlanRequest datos, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(planes.crear(datos, UUID.fromString(jwt.getSubject())));
  }

  @PutMapping("/{id}")
  public Sobre<PlanResponse> editar(
      @PathVariable long id,
      @Valid @RequestBody PlanRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(planes.editar(id, datos, UUID.fromString(jwt.getSubject())));
  }
}
