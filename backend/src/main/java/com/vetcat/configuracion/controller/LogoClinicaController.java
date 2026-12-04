package com.vetcat.configuracion.controller;

import com.vetcat.configuracion.service.LogoClinicaService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Logo de la clínica del token (CON-010). Solo el {@code clinica_admin}. */
@RestController
@RequestMapping("/api/v1/clinica/logo")
@PreAuthorize("hasRole('clinica_admin')")
public class LogoClinicaController {

  private final LogoClinicaService logos;

  public LogoClinicaController(LogoClinicaService logos) {
    this.logos = logos;
  }

  @PutMapping
  public Sobre<Boolean> subir(
      @RequestHeader(HttpHeaders.CONTENT_TYPE) String tipo, @RequestBody byte[] contenido) {
    logos.guardar(clinicaId(), tipo, contenido);
    return Sobre.ok(true);
  }

  @GetMapping
  public ResponseEntity<byte[]> descargar() {
    return logos
        .consultar(clinicaId())
        .map(
            logo ->
                ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_TYPE, logo.tipo())
                    .body(logo.contenido()))
        .orElseGet(() -> ResponseEntity.status(HttpStatus.NOT_FOUND).build());
  }

  @DeleteMapping
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void quitar() {
    logos.quitar(clinicaId());
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }
}
