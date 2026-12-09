package com.vetcat.app.controller;

import com.vetcat.app.dto.VersionAppResponse;
import com.vetcat.app.service.VersionAppService;
import com.vetcat.shared.Sobre;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Versión mínima de la app, pública: se consulta antes de iniciar sesión y no lleva datos de
 * ninguna clínica.
 */
@RestController
@RequestMapping("/api/v1/app")
public class VersionAppController {

  private final VersionAppService versiones;

  public VersionAppController(VersionAppService versiones) {
    this.versiones = versiones;
  }

  @GetMapping("/version")
  public Sobre<VersionAppResponse> version() {
    return Sobre.ok(versiones.version());
  }
}
