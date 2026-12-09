package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.SolicitudCancelacionCita;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.notificaciones.service.AvisosFachada;
import com.vetcat.notificaciones.service.DetalleAviso;
import com.vetcat.notificaciones.service.EventoAviso;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantContext;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * Traduce los cambios de agenda en avisos de dominio (NOT-001 a NOT-004).
 *
 * <p>El destinatario de un aviso de cita es la cuenta vinculada al propietario actual de la
 * mascota. Sin cuenta vinculada no se crea aviso: la clínica lo ve en sus listas y contacta por su
 * cuenta. El detalle (mascota, fecha, estado, motivo) es solo de la bandeja; el push usa el texto
 * general del evento.
 */
@Service
public class AvisosDeAgenda {

  private static final DateTimeFormatter FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

  private final AvisosFachada avisos;
  private final PropietarioFachada propietarios;
  private final MascotaFachada mascotas;
  private final CatalogoFachada catalogo;

  public AvisosDeAgenda(
      AvisosFachada avisos,
      PropietarioFachada propietarios,
      MascotaFachada mascotas,
      CatalogoFachada catalogo) {
    this.avisos = avisos;
    this.propietarios = propietarios;
    this.mascotas = mascotas;
    this.catalogo = catalogo;
  }

  /** Aviso de un cambio de cita al cliente vinculado (NOT-002). */
  public void cita(Cita cita, EventoAviso evento) {
    propietarios
        .clienteVinculadoDeMascota(cita.getMascotaId())
        .ifPresent(
            cliente -> avisos.deCita(cliente, cita.getId(), evento, detalleDeCita(cita, evento)));
  }

  /** La cita la pidió el cliente: el veterinario asignado la debe confirmar (NOT-003). */
  public void citaSolicitada(Cita cita) {
    veterinarioDe(cita)
        .ifPresent(
            veterinario ->
                avisos.deCita(
                    veterinario, cita.getId(), EventoAviso.CITA_SOLICITADA, deCita(cita)));
  }

  /** Solicitud de cancelación del cliente al veterinario asignado (NOT-003). */
  public void solicitudPendiente(Cita cita, SolicitudCancelacionCita solicitud) {
    veterinarioDe(cita)
        .ifPresent(
            veterinario ->
                avisos.deSolicitud(
                    veterinario, solicitud.getId(), EventoAviso.SOLICITUD_PENDIENTE, deCita(cita)));
  }

  /** Resultado de la solicitud al cliente que la pidió, con motivo si lo hay (NOT-004). */
  public void solicitudResuelta(SolicitudCancelacionCita solicitud) {
    avisos.deSolicitud(
        solicitud.getClienteKeycloakId(),
        solicitud.getId(),
        EventoAviso.SOLICITUD_RESUELTA,
        new DetalleAviso(
            null, null, null, null, solicitud.getEstado(), solicitud.getMotivoResolucion()));
  }

  private DetalleAviso detalleDeCita(Cita cita, EventoAviso evento) {
    return switch (evento) {
      case CITA_CANCELADA_POR_BLOQUEO ->
          new DetalleAviso(
              mascotas.nombreDe(cita.getMascotaId()),
              fecha(cita.getInicio()),
              null,
              null,
              null,
              cita.getMotivoCancelacion());
      case CITA_REGISTRADA, CITA_REPROGRAMADA ->
          new DetalleAviso(
              mascotas.nombreDe(cita.getMascotaId()),
              null,
              cita.getEstado(),
              fecha(cita.getInicio()),
              null,
              null);
      case CITA_CONFIRMADA, CITA_CANCELADA ->
          new DetalleAviso(
              mascotas.nombreDe(cita.getMascotaId()), null, cita.getEstado(), null, null, null);
      case CITA_SOLICITADA, SOLICITUD_PENDIENTE -> deCita(cita);
      // Los recordatorios de vacuna no pasan por la agenda; su aviso lo crea
      // VacunasConsultasService.
      case SOLICITUD_RESUELTA, VACUNA_PROXIMA_DOSIS -> null;
    };
  }

  private DetalleAviso deCita(Cita cita) {
    return new DetalleAviso(
        mascotas.nombreDe(cita.getMascotaId()), fecha(cita.getInicio()), null, null, null, null);
  }

  private String fecha(Instant instante) {
    long clinicaId = TenantContext.actual().orElseThrow();
    ZoneId zona = catalogo.zonaHorariaActiva(clinicaId).orElse(ZoneOffset.UTC);
    return FECHA.withZone(zona).format(instante);
  }

  private Optional<UUID> veterinarioDe(Cita cita) {
    long clinicaId = TenantContext.actual().orElseThrow();
    return catalogo.keycloakIdDeVeterinarioActivo(clinicaId, cita.getVeterinarioId());
  }
}
