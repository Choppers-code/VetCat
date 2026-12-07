package com.vetcat.vacunas.controller;

import com.vetcat.shared.Sobre;
import com.vetcat.vacunas.dto.VacunaAlertaResponse;
import com.vetcat.vacunas.dto.VacunaAplicadaResponse;
import com.vetcat.vacunas.service.VacunasConsultasService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Lecturas clínicas de vacunas: cartilla de la mascota y alertas de la clínica activa. */
@RestController
@RequestMapping("/api/v1")
public class VacunasConsultasController {

  private final VacunasConsultasService consultas;

  public VacunasConsultasController(VacunasConsultasService consultas) {
    this.consultas = consultas;
  }

  @GetMapping("/mascotas/{id}/vacunas")
  public Sobre<List<VacunaAplicadaResponse>> cartilla(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.cartilla(id, actor(jwt)));
  }

  @GetMapping("/vacunas/alertas")
  public Sobre<List<VacunaAlertaResponse>> alertas(@AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.alertas(actor(jwt)));
  }

  private static UUID actor(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
