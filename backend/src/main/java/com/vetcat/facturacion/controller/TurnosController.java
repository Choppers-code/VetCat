package com.vetcat.facturacion.controller;

import com.vetcat.facturacion.dto.AbrirTurnoRequest;
import com.vetcat.facturacion.dto.CerrarTurnoRequest;
import com.vetcat.facturacion.dto.TurnoResponse;
import com.vetcat.facturacion.service.TurnosService;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Turno de caja de la clínica del token (FAC-009 y FAC-010). */
@RestController
@RequestMapping("/api/v1/caja/turnos")
@PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
@RequiereFuncion("turno_caja")
public class TurnosController {

  private final TurnosService turnos;

  public TurnosController(TurnosService turnos) {
    this.turnos = turnos;
  }

  @GetMapping
  public Sobre<TurnoResponse> abierto() {
    return Sobre.ok(turnos.abierto().orElse(null));
  }

  @GetMapping("/{id}")
  public Sobre<TurnoResponse> consultar(@PathVariable long id) {
    return Sobre.ok(turnos.consultar(id));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  @PreAuthorize("hasRole('recepcionista')")
  public Sobre<TurnoResponse> abrir(
      @Valid @RequestBody AbrirTurnoRequest datos, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(turnos.abrir(datos.fondo(), UUID.fromString(jwt.getSubject())));
  }

  @PostMapping("/cerrar")
  @PreAuthorize("hasRole('recepcionista')")
  public Sobre<TurnoResponse> cerrar(
      @Valid @RequestBody CerrarTurnoRequest datos, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(turnos.cerrar(datos.contado(), UUID.fromString(jwt.getSubject())));
  }
}
