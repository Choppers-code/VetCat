package com.vetcat.reportes.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.reportes.dto.ReporteCitasResponse;
import com.vetcat.reportes.service.ReporteCitasService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Reporte de citas de la clínica del token (REP-001). Solo el {@code clinica_admin}. */
@RestController
@RequestMapping("/api/v1/reportes/citas")
@PreAuthorize("hasRole('clinica_admin')")
@RequiereFuncion("reportes")
public class ReporteCitasController {

  private final ReporteCitasService reportes;

  public ReporteCitasController(ReporteCitasService reportes) {
    this.reportes = reportes;
  }

  @GetMapping
  public Sobre<ReporteCitasResponse> consultar(
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate desde,
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate hasta,
      @RequestParam(required = false) Long veterinarioId) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    return Sobre.ok(reportes.citas(clinicaId, desde, hasta, veterinarioId));
  }
}
