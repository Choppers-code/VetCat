package com.vetcat.citas.dto;

import java.time.Instant;
import java.util.UUID;

public interface CitaAgendaResponse {
  Long getId();

  Long getMascotaId();

  String getMascotaNombre();

  Long getPropietarioId();

  String getPropietarioNombre();

  Long getVeterinarioId();

  UUID getVeterinarioKeycloakId();

  String getTipo();

  Long getConsultorioId();

  String getConsultorioNombre();

  String getDireccion();

  Instant getInicio();

  Instant getFin();

  String getEstado();

  String getMotivo();

  Long getReprogramadaDe();
}
