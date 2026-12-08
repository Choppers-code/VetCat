package com.vetcat.notificaciones.controller;

import com.vetcat.notificaciones.dto.NotificacionDtos.BandejaResponse;
import com.vetcat.notificaciones.dto.NotificacionDtos.ContadorResponse;
import com.vetcat.notificaciones.service.NotificacionesService;
import com.vetcat.shared.Sobre;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Bandeja de avisos del usuario en la clínica del token (NOT-005). */
@Validated
@RestController
@RequestMapping("/api/v1/notificaciones")
public class NotificacionesController {

  private final NotificacionesService notificaciones;

  public NotificacionesController(NotificacionesService notificaciones) {
    this.notificaciones = notificaciones;
  }

  @GetMapping
  public Sobre<BandejaResponse> bandeja(
      @RequestParam(defaultValue = "50") @Min(1) @Max(100) int limite,
      @RequestParam(required = false) Long antesDe,
      @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(notificaciones.bandeja(identidad, limite, antesDe));
  }

  @GetMapping("/contador")
  public Sobre<ContadorResponse> contador(@AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(notificaciones.contador(identidad));
  }

  @PutMapping("/{id}/leida")
  public Sobre<Void> marcarLeida(@PathVariable long id, @AuthenticationPrincipal Jwt identidad) {
    notificaciones.marcarLeida(id, identidad);
    return Sobre.ok(null);
  }

  @PutMapping("/leidas")
  public Sobre<ContadorResponse> marcarTodasLeidas(@AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(notificaciones.marcarTodasLeidas(identidad));
  }
}
