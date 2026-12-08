package com.vetcat.citas.dto;

import java.time.Instant;
import java.util.UUID;

/** Fila de la consulta de agenda; las horas salen en UTC de la base. */
public interface CitaAgendaFila {
  Long getId();

  Long getMascotaId();

  String getMascotaNombre();

  Long getPropietarioId();

  String getPropietarioNombre();

  Long getVeterinarioId();

  UUID getVeterinarioKeycloakId();

  String getVeterinarioNombre();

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
