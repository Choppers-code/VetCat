package com.vetcat.planes.controller;

import com.vetcat.planes.dto.PagoPlanRequest;
import com.vetcat.planes.dto.PagoPlanResponse;
import com.vetcat.planes.service.PagoPlanService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Registro de pagos del plan; solo el super_admin (PLA-006). */
@RestController
@RequestMapping("/api/v1/plataforma/clinicas/{clinicaId}/pagos")
@PreAuthorize("hasRole('super_admin')")
public class PagoPlanController {

  private final PagoPlanService pagos;

  public PagoPlanController(PagoPlanService pagos) {
    this.pagos = pagos;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<PagoPlanResponse> registrar(
      @PathVariable long clinicaId,
      @Valid @RequestBody PagoPlanRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(pagos.registrar(clinicaId, datos, UUID.fromString(jwt.getSubject())));
  }
}
