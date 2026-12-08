package com.vetcat.portal.controller;

import com.vetcat.citas.service.AgendaDelPortalFachada;
import com.vetcat.citas.service.AgendaDelPortalFachada.Franja;
import com.vetcat.citas.service.AgendaDelPortalFachada.Veterinario;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.shared.Sobre;
import java.time.LocalDate;
import java.util.List;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Veterinarios y horarios libres para que el cliente pida una cita (AGE-017). */
@RestController
@RequestMapping("/api/v1/portal")
@PreAuthorize("hasRole('cliente')")
@RequiereFuncion("portal_cliente")
public class PortalAgendaController {

  private final AgendaDelPortalFachada agenda;

  public PortalAgendaController(AgendaDelPortalFachada agenda) {
    this.agenda = agenda;
  }

  @GetMapping("/veterinarios")
  public Sobre<List<Veterinario>> veterinarios() {
    return Sobre.ok(agenda.veterinarios());
  }

  @GetMapping("/disponibilidad")
  public Sobre<List<Franja>> disponibilidad(
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fecha,
      @RequestParam long veterinarioId,
      @RequestParam(defaultValue = "30") int duracionMinutos) {
    return Sobre.ok(agenda.franjas(fecha, veterinarioId, duracionMinutos));
  }
}
