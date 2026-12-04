package com.vetcat.expediente.controller;

import com.vetcat.expediente.dto.ConsultaResumenResponse;
import com.vetcat.expediente.service.ConsultasService;
import com.vetcat.shared.PaginaResponse;
import com.vetcat.shared.Sobre;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Historial clínico de una mascota, auditado (EXP-007). Leen veterinario y clinica_admin. */
@RestController
@RequestMapping("/api/v1/mascotas/{id}/consultas")
@PreAuthorize("hasAnyRole('veterinario', 'clinica_admin')")
@Validated
public class HistorialController {

  private final ConsultasService consultas;

  public HistorialController(ConsultasService consultas) {
    this.consultas = consultas;
  }

  @GetMapping
  public Sobre<PaginaResponse<ConsultaResumenResponse>> historial(
      @PathVariable long id,
      @RequestParam(defaultValue = "0") @Min(value = 0, message = "La página empieza en 0")
          int page,
      @RequestParam(defaultValue = "20")
          @Min(value = 1, message = "El tamaño va de 1 a 100")
          @Max(value = 100, message = "El tamaño va de 1 a 100")
          int size,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.historial(id, page, size, UUID.fromString(jwt.getSubject())));
  }
}
