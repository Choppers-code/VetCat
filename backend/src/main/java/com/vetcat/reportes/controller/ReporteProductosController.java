package com.vetcat.reportes.controller;

import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.reportes.dto.ReporteProductosResponse;
import com.vetcat.reportes.service.ReporteProductosService;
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

/** Reporte de productos de la clínica del token (REP-004). Solo el {@code clinica_admin}. */
@RestController
@RequestMapping("/api/v1/reportes/productos")
@PreAuthorize("hasRole('clinica_admin')")
@RequiereFuncion("reportes")
public class ReporteProductosController {

  private final ReporteProductosService reportes;

  public ReporteProductosController(ReporteProductosService reportes) {
    this.reportes = reportes;
  }

  @GetMapping
  public Sobre<ReporteProductosResponse> consultar(
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate desde,
      @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate hasta) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    return Sobre.ok(reportes.productos(clinicaId, desde, hasta));
  }
}
