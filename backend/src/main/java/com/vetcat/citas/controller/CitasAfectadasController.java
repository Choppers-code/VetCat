package com.vetcat.citas.controller;

import com.vetcat.citas.dto.CitaAfectadaResponse;
import com.vetcat.citas.service.CitasAfectadasService;
import com.vetcat.shared.Sobre;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Citas que se verían afectadas antes de dar de baja un consultorio o un veterinario, o cambiar un
 * horario (CON-005 a CON-009). Solo lectura y solo el {@code clinica_admin}.
 */
@RestController
@RequestMapping("/api/v1")
@PreAuthorize("hasRole('clinica_admin')")
public class CitasAfectadasController {

  private final CitasAfectadasService afectadas;

  public CitasAfectadasController(CitasAfectadasService afectadas) {
    this.afectadas = afectadas;
  }

  @GetMapping("/consultorios/{id}/citas-afectadas")
  public Sobre<List<CitaAfectadaResponse>> deConsultorio(@PathVariable long id) {
    return Sobre.ok(afectadas.deConsultorio(id));
  }

  @GetMapping("/veterinarios/{id}/citas-afectadas")
  public Sobre<List<CitaAfectadaResponse>> deVeterinario(@PathVariable long id) {
    return Sobre.ok(afectadas.deVeterinario(id));
  }
}
