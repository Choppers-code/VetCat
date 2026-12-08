package com.vetcat.citas.controller;

import com.vetcat.citas.dto.CitaAgendaResponse;
import com.vetcat.citas.dto.CitaRequest;
import com.vetcat.citas.dto.CitaResponse;
import com.vetcat.citas.dto.SolicitudCancelacionPendienteResponse;
import com.vetcat.citas.dto.SolicitudCancelacionRequest;
import com.vetcat.citas.dto.SolicitudCancelacionResponse;
import com.vetcat.citas.dto.VeterinarioResponse;
import com.vetcat.citas.service.CitasService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class CitasController {

  private final CitasService citas;

  public CitasController(CitasService citas) {
    this.citas = citas;
  }

  @GetMapping("/citas")
  public Sobre<List<CitaAgendaResponse>> listar(
      @RequestParam(required = false) String desde,
      @RequestParam(required = false) String hasta,
      @RequestParam(required = false) Long veterinarioId,
      @RequestParam(required = false) Long consultorioId) {
    return Sobre.ok(citas.consultarAgenda(desde, hasta, veterinarioId, consultorioId));
  }

  @GetMapping("/citas/{id}")
  public Sobre<CitaAgendaResponse> consultar(@PathVariable long id) {
    return Sobre.ok(citas.consultarCita(id));
  }

  @GetMapping("/veterinarios")
  public Sobre<List<VeterinarioResponse>> veterinarios() {
    return Sobre.ok(citas.veterinarios());
  }

  @PostMapping("/citas")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> crear(
      @Valid @RequestBody CitaRequest request, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.crear(request, identidad));
  }

  @PostMapping("/citas/solicitudes")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> solicitar(
      @Valid @RequestBody CitaRequest request, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.crear(request, identidad));
  }

  @PostMapping("/citas/{id}/solicitud-cancelacion")
  public Sobre<SolicitudCancelacionResponse> solicitarCancelacion(
      @PathVariable long id,
      @Valid @RequestBody SolicitudCancelacionRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.solicitarCancelacion(id, request, identidad));
  }

  @PostMapping("/citas/{id}/cancelacion/aprobar")
  public Sobre<SolicitudCancelacionResponse> aprobarCancelacion(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.aprobarCancelacion(id, identidad));
  }

  @PostMapping("/citas/{id}/cancelacion/rechazar")
  public Sobre<SolicitudCancelacionResponse> rechazarCancelacion(
      @PathVariable long id,
      @Valid @RequestBody(required = false) SolicitudCancelacionRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.rechazarCancelacion(id, request, identidad));
  }

  @PostMapping("/citas/{id}/cancelar")
  public Sobre<CitaResponse> cancelar(
      @PathVariable long id,
      @Valid @RequestBody SolicitudCancelacionRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.cancelar(id, request, identidad));
  }

  @GetMapping("/citas/solicitudes-cancelacion")
  public Sobre<List<SolicitudCancelacionPendienteResponse>> solicitudesDeCancelacion(
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.solicitudesDeCancelacionPendientes(identidad));
  }

  @PostMapping("/citas/{id}/confirmar")
  public Sobre<CitaResponse> confirmar(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.confirmar(id, identidad));
  }

  @PostMapping("/citas/{id}/atender")
  public Sobre<CitaResponse> atender(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.atender(id, identidad));
  }

  @PostMapping("/citas/{id}/no-asistio")
  public Sobre<CitaResponse> marcarNoAsistio(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.marcarNoAsistio(id, identidad));
  }

  @PostMapping("/citas/{id}/reprogramar")
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<CitaResponse> reprogramar(
      @PathVariable long id,
      @Valid @RequestBody CitaRequest request,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(citas.reprogramar(id, request, identidad));
  }
}
