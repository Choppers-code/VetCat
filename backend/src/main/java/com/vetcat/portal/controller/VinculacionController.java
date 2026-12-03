package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.dto.CodigoVinculacionResponse;
import com.vetcat.portal.service.VinculacionService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Código de vinculación desde la ficha del propietario (IDA-008). Personal de la clínica. */
@RestController
@RequestMapping("/api/v1/portal/propietarios/{propietarioId}/codigo-vinculacion")
@PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
@RequiereFuncion("portal_cliente")
public class VinculacionController {

  private final VinculacionService vinculacion;

  public VinculacionController(VinculacionService vinculacion) {
    this.vinculacion = vinculacion;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CodigoVinculacionResponse> generar(
      @PathVariable long propietarioId, @AuthenticationPrincipal Jwt jwt) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    return Sobre.ok(
        vinculacion.generar(clinicaId, UUID.fromString(jwt.getSubject()), propietarioId));
  }
}
