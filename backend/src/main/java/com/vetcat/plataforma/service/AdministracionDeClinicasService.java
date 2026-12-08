package com.vetcat.plataforma.service;

import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** Escrituras de la consola de plataforma sobre las clínicas (CLI-001 y CLI-002). */
@Service
public class AdministracionDeClinicasService {

  private final AprovisionamientoClinicaService aprovisionamiento;

  public AdministracionDeClinicasService(AprovisionamientoClinicaService aprovisionamiento) {
    this.aprovisionamiento = aprovisionamiento;
  }

  /**
   * Da de alta la clínica, su esquema y su administrador (CLI-001 y CLI-002). Sin transacción
   * propia: el aprovisionamiento ya deshace lo creado si algo falla.
   */
  public ClinicaResponse darDeAlta(AltaClinicaRequest datos, UUID actor) {
    return aprovisionamiento.aprovisionar(datos, actor);
  }
}
