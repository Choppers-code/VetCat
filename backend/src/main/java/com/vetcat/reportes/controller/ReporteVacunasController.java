package com.vetcat.reportes.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.reportes.dto.ReporteVacunasResponse;
import com.vetcat.reportes.service.ReporteVacunasService;
import com.vetcat.shared.Sobre;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Reporte de vacunas aplicadas de la clínica del token (REP-003). Solo el {@code clinica_admin}.
 */
@RestController
@RequestMapping("/api/v1/reportes/vacunas")
@PreAuthorize("hasRole('clinica_admin')")
@RequiereFuncion("reportes")
public class ReporteVacunasController {

  private final ReporteVacunasService reportes;

  public ReporteVacunasController(ReporteVacunasService reportes) {
    this.reportes = reportes;
  }

  @GetMapping
  public Sobre<ReporteVacunasResponse> consultar(
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate desde,
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate hasta) {
    return Sobre.ok(reportes.vacunas(desde, hasta));
  }
}
