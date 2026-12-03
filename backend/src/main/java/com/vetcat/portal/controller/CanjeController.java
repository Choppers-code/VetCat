package com.vetcat.portal.controller;

import com.vetcat.portal.dto.CanjeRequest;
import com.vetcat.portal.dto.VinculacionResponse;
import com.vetcat.portal.service.VinculacionService;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Canje del código de vinculación (IDA-008).
 *
 * <p>Se autentica con el token de identidad, no con el de clínica: quien canjea todavía no
 * pertenece a ninguna, y la clínica sale del propio código. Por eso vive bajo {@code
 * /api/v1/sesion}.
 */
@RestController
@RequestMapping("/api/v1/sesion/vinculaciones")
public class CanjeController {

  private final VinculacionService vinculacion;

  public CanjeController(VinculacionService vinculacion) {
    this.vinculacion = vinculacion;
  }

  @PostMapping
  public Sobre<VinculacionResponse> canjear(
      @Valid @RequestBody CanjeRequest datos, @AuthenticationPrincipal Jwt identidad) {
    return Sobre.ok(vinculacion.canjear(UUID.fromString(identidad.getSubject()), datos.codigo()));
  }
}
