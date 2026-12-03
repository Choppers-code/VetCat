package com.vetcat.expediente.controller;

import com.vetcat.expediente.dto.ConsultaEscrituraResponse;
import com.vetcat.expediente.dto.ConsultaRequest;
import com.vetcat.expediente.dto.ConsultaVersionRequest;
import com.vetcat.expediente.service.ConsultasService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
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
 * Consultas del expediente. Escribe solo el {@code veterinario}. La clínica sale del token y el
 * autor, de su {@code sub}.
 */
@RestController
@RequestMapping("/api/v1/consultas")
public class ConsultasController {

  private final ConsultasService consultas;

  public ConsultasController(ConsultasService consultas) {
    this.consultas = consultas;
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  @PreAuthorize("hasRole('veterinario')")
  public Sobre<ConsultaEscrituraResponse> abrir(
      @RequestBody ConsultaRequest peticion, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.abrir(peticion, actor(jwt)));
  }

  @PutMapping("/{id}")
  @PreAuthorize("hasRole('veterinario')")
  public Sobre<ConsultaEscrituraResponse> guardar(
      @PathVariable long id,
      @Valid @RequestBody ConsultaVersionRequest datos,
      @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.guardar(id, datos, actor(jwt)));
  }

  static UUID actor(Jwt jwt) {
    return UUID.fromString(jwt.getSubject());
  }
}
