package com.vetcat.citas.controller;

import com.vetcat.citas.dto.CitaRequest;
import com.vetcat.citas.dto.CitaResponse;
import com.vetcat.citas.dto.SolicitudCancelacionRequest;
import com.vetcat.citas.dto.SolicitudCancelacionResponse;
import com.vetcat.citas.service.CitasService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/citas")
public class CitasController {

  private final CitasService citas;

  public CitasController(CitasService citas) {
    this.citas = citas;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> crear(
      @Valid @RequestBody CitaRequest request, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.crear(request, identidad));
  }

  @PostMapping("/solicitudes")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> solicitar(
      @Valid @RequestBody CitaRequest request, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.crear(request, identidad));
  }

  @PostMapping("/{id}/solicitud-cancelacion")
  public Sobre<SolicitudCancelacionResponse> solicitarCancelacion(
      @PathVariable long id,
      @Valid @RequestBody SolicitudCancelacionRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.solicitarCancelacion(id, request, identidad));
  }

  @PostMapping("/{id}/cancelacion/aprobar")
  public Sobre<SolicitudCancelacionResponse> aprobarCancelacion(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.aprobarCancelacion(id, identidad));
  }

  @PostMapping("/{id}/cancelacion/rechazar")
  public Sobre<SolicitudCancelacionResponse> rechazarCancelacion(
      @PathVariable long id,
      @Valid @RequestBody(required = false) SolicitudCancelacionRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.rechazarCancelacion(id, request, identidad));
  }

  @PostMapping("/{id}/confirmar")
  public Sobre<CitaResponse> confirmar(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.confirmar(id, identidad));
  }

  @PostMapping("/{id}/atender")
  public Sobre<CitaResponse> atender(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.atender(id, identidad));
  }

  @PostMapping("/{id}/no-asistio")
  public Sobre<CitaResponse> marcarNoAsistio(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.marcarNoAsistio(id, identidad));
  }

  @PostMapping("/{id}/reprogramar")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> reprogramar(
      @PathVariable long id,
      @Valid @RequestBody CitaRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.reprogramar(id, request, identidad));
  }
}
