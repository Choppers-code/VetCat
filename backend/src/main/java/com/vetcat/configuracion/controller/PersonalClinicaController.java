package com.vetcat.configuracion.controller;

import com.vetcat.configuracion.dto.MiembroResponse;
import com.vetcat.configuracion.dto.PersonalRequest;
import com.vetcat.configuracion.dto.RolesRequest;
import com.vetcat.configuracion.service.PersonalClinicaService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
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

/**
 * Personal de la clínica del token (CON-002 a CON-004). Solo el {@code clinica_admin}.
 *
 * <p>La clínica sale del token y quien hace el cambio, de su {@code sub}; ninguno viene en la
 * petición. La persona se identifica por su identificador de Keycloak: crear la cuenta por correo
 * depende de la integración con Keycloak y no está aquí.
 */
@RestController
@RequestMapping("/api/v1/clinica/personal")
@PreAuthorize("hasRole('clinica_admin')")
public class PersonalClinicaController {

  private final PersonalClinicaService personal;

  public PersonalClinicaController(PersonalClinicaService personal) {
    this.personal = personal;
  }

  @GetMapping
  public Sobre<List<MiembroResponse>> listar() {
    return Sobre.ok(personal.listar(clinicaId()));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<MiembroResponse> agregar(
      @Valid @RequestBody PersonalRequest datos, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(
        personal.agregar(
            clinicaId(), actor(jwt), datos.keycloakId(), datos.roles(), datos.nombre()));
  }

  @PutMapping("/{keycloakId}/roles")
  public Sobre<MiembroResponse> cambiarRoles(
      @PathVariable UUID keycloakId,
      @Valid @RequestBody RolesRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(
        personal.cambiarRoles(clinicaId(), actor(jwt), keycloakId, datos.roles(), datos.nombre()));
  }

  @PostMapping("/{keycloakId}/desactivar")
  public Sobre<MiembroResponse> desactivar(@PathVariable UUID keycloakId) {
    return Sobre.ok(personal.desactivar(clinicaId(), keycloakId));
  }

  @PostMapping("/{keycloakId}/reactivar")
  public Sobre<MiembroResponse> reactivar(@PathVariable UUID keycloakId) {
    return Sobre.ok(personal.reactivar(clinicaId(), keycloakId));
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  private static UUID actor(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
