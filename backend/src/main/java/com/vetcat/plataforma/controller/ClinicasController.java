package com.vetcat.plataforma.controller;

import com.vetcat.plataforma.dto.ClinicaDePlataformaResponse;
import com.vetcat.plataforma.service.ClinicasDePlataformaService;
import com.vetcat.shared.Sobre;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Clínicas de la plataforma para la consola (CLI-001 y CLI-007). Solo el super_admin. */
@RestController
@RequestMapping("/api/v1/plataforma/clinicas")
@PreAuthorize("hasRole('super_admin')")
public class ClinicasController {

  private final ClinicasDePlataformaService clinicas;

  public ClinicasController(ClinicasDePlataformaService clinicas) {
    this.clinicas = clinicas;
  }

  @GetMapping
  public Sobre<List<ClinicaDePlataformaResponse>> listar() {
    return Sobre.ok(clinicas.listar());
  }
}
