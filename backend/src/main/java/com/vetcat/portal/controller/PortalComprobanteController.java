package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.service.PortalComprobanteService;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Comprobante en PDF de una cita propia (AGE-015). Solo el rol {@code cliente}. */
@RestController
@RequestMapping("/api/v1/portal/citas")
@PreAuthorize("hasRole('cliente')")
@RequiereFuncion("portal_cliente")
public class PortalComprobanteController {

  private final PortalComprobanteService comprobantes;

  public PortalComprobanteController(PortalComprobanteService comprobantes) {
    this.comprobantes = comprobantes;
  }

  @GetMapping("/{id}/comprobante.pdf")
  public ResponseEntity<byte[]> descargar(@PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return ResponseEntity.ok()
        .contentType(MediaType.APPLICATION_PDF)
        .cacheControl(CacheControl.noStore())
        .header(
            HttpHeaders.CONTENT_DISPOSITION,
            ContentDisposition.attachment().filename("cita-" + id + ".pdf").build().toString())
        .body(comprobantes.generar(id, UUID.fromString(jwt.getSubject())));
  }
}
