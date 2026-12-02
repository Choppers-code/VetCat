package com.vetcat.citas.controller;

import com.vetcat.citas.dto.BloqueoRequest;
import com.vetcat.citas.dto.BloqueoResponse;
import com.vetcat.citas.service.BloqueosAgendaService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/bloqueos")
public class BloqueosAgendaController {

  private final BloqueosAgendaService bloqueos;

  public BloqueosAgendaController(BloqueosAgendaService bloqueos) {
    this.bloqueos = bloqueos;
  }

  @GetMapping
  public Sobre<List<BloqueoResponse>> consultar(
      @RequestParam OffsetDateTime desde,
      @RequestParam OffsetDateTime hasta,
      @RequestParam(required = false) Long consultorioId,
      @RequestParam(required = false) Long veterinarioId,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(bloqueos.consultar(desde, hasta, consultorioId, veterinarioId, identidad));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<BloqueoResponse> crear(
      @Valid @RequestBody BloqueoRequest request, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(bloqueos.crear(request, identidad));
  }

  @DeleteMapping("/{id}")
  public Sobre<BloqueoResponse> darDeBaja(
      @PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(bloqueos.darDeBaja(id, identidad));
  }
}
