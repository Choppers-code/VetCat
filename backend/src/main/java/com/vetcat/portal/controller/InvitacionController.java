package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.dto.InvitacionResponse;
import com.vetcat.portal.service.InvitacionService;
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

/**
 * Invitación por correo al portal desde la ficha del propietario (IDA-007). Personal de la clínica;
 * el código manual de IDA-008 sigue disponible sin correo.
 */
@RestController
@RequestMapping("/api/v1/portal/propietarios/{propietarioId}/invitacion")
@PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
@RequiereFuncion("portal_cliente")
public class InvitacionController {

  private final InvitacionService invitaciones;

  public InvitacionController(InvitacionService invitaciones) {
    this.invitaciones = invitaciones;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.ACCEPTED)
  public Sobre<InvitacionResponse> invitar(
      @PathVariable long propietarioId, @AuthenticationPrincipal Jwt jwt) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    return Sobre.ok(
        invitaciones.invitar(clinicaId, UUID.fromString(jwt.getSubject()), propietarioId));
  }
}
