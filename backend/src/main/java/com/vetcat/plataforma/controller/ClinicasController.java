package com.vetcat.plataforma.controller;

import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaDePlataformaResponse;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.service.AdministracionDeClinicasService;
import com.vetcat.plataforma.service.ClinicasDePlataformaService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Clínicas de la plataforma para la consola (CLI-001, CLI-002 y CLI-007). Solo super_admin. */
@RestController
@RequestMapping("/api/v1/plataforma/clinicas")
@PreAuthorize("hasRole('super_admin')")
public class ClinicasController {

  private final ClinicasDePlataformaService clinicas;
  private final AdministracionDeClinicasService administracion;

  public ClinicasController(
      ClinicasDePlataformaService clinicas, AdministracionDeClinicasService administracion) {
    this.clinicas = clinicas;
    this.administracion = administracion;
  }

  @GetMapping
  public Sobre<List<ClinicaDePlataformaResponse>> listar() {
    return Sobre.ok(clinicas.listar());
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<ClinicaResponse> alta(
      @Valid @RequestBody AltaClinicaRequest datos, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(administracion.darDeAlta(datos, UUID.fromString(jwt.getSubject())));
  }
}
