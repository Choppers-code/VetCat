package com.vetcat.citas.dto;

import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.UUID;

/**
 * Cita de la agenda con sus nombres. Inicio y fin salen en la zona horaria de la clínica, con su
 * desplazamiento: la app muestra la hora de pared de la clínica sin convertirla.
 */
public record CitaAgendaResponse(
    Long id,
    Long mascotaId,
    String mascotaNombre,
    Long propietarioId,
    String propietarioNombre,
    Long veterinarioId,
    UUID veterinarioKeycloakId,
    String veterinarioNombre,
    String tipo,
    Long consultorioId,
    String consultorioNombre,
    String direccion,
    OffsetDateTime inicio,
    OffsetDateTime fin,
    String estado,
    String motivo,
    Long reprogramadaDe) {

  public static CitaAgendaResponse de(CitaAgendaFila fila, ZoneId zona) {
    return new CitaAgendaResponse(
        fila.getId(),
        fila.getMascotaId(),
        fila.getMascotaNombre(),
        fila.getPropietarioId(),
        fila.getPropietarioNombre(),
        fila.getVeterinarioId(),
        fila.getVeterinarioKeycloakId(),
        fila.getVeterinarioNombre(),
        fila.getTipo(),
        fila.getConsultorioId(),
        fila.getConsultorioNombre(),
        fila.getDireccion(),
        fila.getInicio().atZone(zona).toOffsetDateTime(),
        fila.getFin().atZone(zona).toOffsetDateTime(),
        fila.getEstado(),
        fila.getMotivo(),
        fila.getReprogramadaDe());
  }
}
