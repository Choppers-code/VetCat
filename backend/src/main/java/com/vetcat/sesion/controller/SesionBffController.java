package com.vetcat.sesion.controller;

import com.vetcat.sesion.dto.CierreRequest;
import com.vetcat.sesion.dto.RenovacionRequest;
import com.vetcat.sesion.dto.SesionRequest;
import com.vetcat.sesion.dto.SesionResponse;
import com.vetcat.sesion.service.SesionBffService;
import com.vetcat.shared.Sobre;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Login propio: la consola y la app mandan correo y contraseña a la API y esta canjea en Keycloak
 * (ADR-0013). Son endpoints públicos a propósito: quien llama todavía no tiene un token.
 *
 * <p>La sesión de clínica (listar clínicas y abrir una) sigue en {@link
 * com.vetcat.sesion.SesionController} y exige el token de identidad.
 */
@RestController
@RequestMapping("/api/v1/sesion")
public class SesionBffController {

  private final SesionBffService sesion;

  public SesionBffController(SesionBffService sesion) {
    this.sesion = sesion;
  }

  /** Canjea las credenciales y devuelve los tokens de Keycloak. */
  @PostMapping
  public Sobre<SesionResponse> iniciar(
      @Valid @RequestBody SesionRequest solicitud, HttpServletRequest peticion) {
    return Sobre.ok(sesion.iniciar(solicitud, peticion.getRemoteAddr()));
  }

  /** Renueva la sesión con el token de refresco. */
  @PostMapping("/renovar")
  public Sobre<SesionResponse> renovar(@Valid @RequestBody RenovacionRequest solicitud) {
    return Sobre.ok(sesion.renovar(solicitud.refresco()));
  }

  /** Revoca la sesión en Keycloak; es idempotente. */
  @PostMapping("/cerrar")
  public Sobre<Void> cerrar(@Valid @RequestBody CierreRequest solicitud) {
    sesion.cerrar(solicitud.refresco());
    return Sobre.ok(null);
  }
}
