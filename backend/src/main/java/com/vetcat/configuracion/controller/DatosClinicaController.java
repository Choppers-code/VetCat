package com.vetcat.configuracion.controller;

import com.vetcat.configuracion.dto.DatosClinicaRequest;
import com.vetcat.configuracion.dto.DatosClinicaResponse;
import com.vetcat.configuracion.service.DatosClinicaService;
import com.vetcat.shared.Sobre;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Datos generales de la clínica del token (CON-001). Solo el {@code clinica_admin}. */
@RestController
@RequestMapping("/api/v1/clinica/datos")
@PreAuthorize("hasRole('clinica_admin')")
public class DatosClinicaController {

  private final DatosClinicaService datos;

  public DatosClinicaController(DatosClinicaService datos) {
    this.datos = datos;
  }

  @GetMapping
  public Sobre<DatosClinicaResponse> consultar() {
    return Sobre.ok(datos.consultar(clinicaId()));
  }

  @PutMapping
  public Sobre<DatosClinicaResponse> editar(@Valid @RequestBody DatosClinicaRequest peticion) {
    return Sobre.ok(datos.editar(clinicaId(), peticion));
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }
}
