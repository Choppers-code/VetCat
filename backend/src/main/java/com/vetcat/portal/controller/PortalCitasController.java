package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.dto.CitaPortalResponse;
import com.vetcat.portal.service.PortalCitasService;
import com.vetcat.shared.Sobre;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Citas del cliente en la clínica del token (AGE-014 y POR-002). Solo el rol {@code cliente}. */
@RestController
@RequestMapping("/api/v1/portal/citas")
@PreAuthorize("hasRole('cliente')")
@RequiereFuncion("portal_cliente")
public class PortalCitasController {

  private final PortalCitasService citas;

  public PortalCitasController(PortalCitasService citas) {
    this.citas = citas;
  }

  @GetMapping
  public Sobre<List<CitaPortalResponse>> listar(
      @RequestParam(defaultValue = "false") boolean proximas, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(citas.listar(UUID.fromString(jwt.getSubject()), proximas));
  }

  @GetMapping("/{id}")
  public Sobre<CitaPortalResponse> consultar(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(citas.consultar(UUID.fromString(jwt.getSubject()), id));
  }
}
