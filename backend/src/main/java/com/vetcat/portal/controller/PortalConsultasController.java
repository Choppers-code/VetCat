package com.vetcat.portal.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.portal.dto.ConsultaPortalResponse;
import com.vetcat.portal.service.PortalConsultasService;
import com.vetcat.shared.Sobre;
import java.util.List;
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

/** Consultas y receta del cliente en la clínica del token. Solo el rol {@code cliente}. */
@RestController
@RequestMapping("/api/v1/portal")
@PreAuthorize("hasRole('cliente')")
@RequiereFuncion("portal_cliente")
public class PortalConsultasController {

  private final PortalConsultasService consultas;

  public PortalConsultasController(PortalConsultasService consultas) {
    this.consultas = consultas;
  }

  @GetMapping("/mascotas/{id}/consultas")
  public Sobre<List<ConsultaPortalResponse>> listar(
      @PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return Sobre.ok(consultas.listar(UUID.fromString(jwt.getSubject()), id));
  }

  @GetMapping("/consultas/{id}/receta.pdf")
  public ResponseEntity<byte[]> receta(@PathVariable long id, @AuthenticationPrincipal Jwt jwt) {
    return ResponseEntity.ok()
        .contentType(MediaType.APPLICATION_PDF)
        .cacheControl(CacheControl.noStore())
        .header(
            HttpHeaders.CONTENT_DISPOSITION,
            ContentDisposition.attachment().filename("receta-" + id + ".pdf").build().toString())
        .body(consultas.receta(UUID.fromString(jwt.getSubject()), id));
  }
}
