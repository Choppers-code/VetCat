package com.vetcat.app.service;

import com.vetcat.app.VersionAppProperties;
import com.vetcat.app.dto.VersionAppResponse;
import org.springframework.stereotype.Service;

/** Publica la versión mínima configurada; no guarda estado ni consulta la base. */
@Service
public class VersionAppService {

  private final VersionAppProperties propiedades;

  public VersionAppService(VersionAppProperties propiedades) {
    this.propiedades = propiedades;
  }

  public VersionAppResponse version() {
    return new VersionAppResponse(propiedades.versionMinima());
  }
}
