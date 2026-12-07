package com.vetcat.vacunas.controller;

import com.vetcat.shared.Sobre;
import com.vetcat.vacunas.dto.VacunaAplicacionRequest;
import com.vetcat.vacunas.dto.VacunaAplicacionVersionRequest;
import com.vetcat.vacunas.dto.VacunaAplicadaResponse;
import com.vetcat.vacunas.service.VacunasAplicacionesService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Aplicaciones de vacunas: solo el veterinario aplica o corrige; clínica y autor salen del token.
 */
@RestController
@RequestMapping("/api/v1/vacunas/aplicaciones")
public class VacunasAplicacionesController {

  private final VacunasAplicacionesService aplicaciones;

  public VacunasAplicacionesController(VacunasAplicacionesService aplicaciones) {
    this.aplicaciones = aplicaciones;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<VacunaAplicadaResponse> registrar(
      @Valid @RequestBody VacunaAplicacionRequest peticion, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(aplicaciones.registrar(peticion, actor(jwt)));
  }

  @PutMapping("/{id}")
  public Sobre<VacunaAplicadaResponse> corregir(
      @PathVariable long id,
      @Valid @RequestBody VacunaAplicacionVersionRequest peticion,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(aplicaciones.corregir(id, peticion, actor(jwt)));
  }

  private static UUID actor(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
