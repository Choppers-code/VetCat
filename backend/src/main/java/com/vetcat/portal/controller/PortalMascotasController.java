package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.dto.CarnetVacunaResponse;
import com.vetcat.portal.dto.MascotaPortalResponse;
import com.vetcat.portal.service.PortalMascotasService;
import com.vetcat.portal.service.PortalVacunasService;
import com.vetcat.shared.Sobre;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Mascotas del cliente en la clínica del token (POR-001). Solo el rol {@code cliente}. */
@RestController
@RequestMapping("/api/v1/portal/mascotas")
@PreAuthorize("hasRole('cliente')")
@RequiereFuncion("portal_cliente")
public class PortalMascotasController {

  static final String SIN_VINCULAR = "Pídele a tu clínica un código de vinculación";

  private final PortalMascotasService mascotas;
  private final PortalVacunasService vacunas;

  public PortalMascotasController(PortalMascotasService mascotas, PortalVacunasService vacunas) {
    this.mascotas = mascotas;
    this.vacunas = vacunas;
  }

  @GetMapping
  public Sobre<List<MascotaPortalResponse>> listar(@AuthenticationPrincipal Jwt jwt) {
    List<MascotaPortalResponse> propias = mascotas.listar(cuenta(jwt));
    return propias.isEmpty() ? new Sobre<>(true, SIN_VINCULAR, propias) : Sobre.ok(propias);
  }

  @GetMapping("/{id}")
  public Sobre<MascotaPortalResponse> obtener(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(mascotas.obtener(cuenta(jwt), id));
  }

  @GetMapping("/{id}/vacunas")
  public Sobre<List<CarnetVacunaResponse>> carnet(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(vacunas.carnet(cuenta(jwt), id));
  }

  private static UUID cuenta(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
