package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.SolicitudCancelacionCita;
import com.vetcat.notificaciones.service.AvisosFachada;
import com.vetcat.notificaciones.service.EventoAviso;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantContext;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * Traduce los cambios de agenda en avisos de dominio (NOT-001 a NOT-004).
 *
 * <p>El destinatario de un aviso de cita es la cuenta vinculada al propietario actual de la
 * mascota. Sin cuenta vinculada no se crea aviso: la clínica lo ve en sus listas y contacta por su
 * cuenta.
 */
@Service
public class AvisosDeAgenda {

  private final AvisosFachada avisos;
  private final PropietarioFachada propietarios;
  private final CatalogoFachada catalogo;

  public AvisosDeAgenda(
      AvisosFachada avisos, PropietarioFachada propietarios, CatalogoFachada catalogo) {
    this.avisos = avisos;
    this.propietarios = propietarios;
    this.catalogo = catalogo;
  }

  /** Aviso de un cambio de cita al cliente vinculado. */
  public void cita(Cita cita, EventoAviso evento) {
    propietarios
        .clienteVinculadoDeMascota(cita.getMascotaId())
        .ifPresent(cliente -> avisos.deCita(cliente, cita.getId(), evento));
  }

  /** La cita la pidió el cliente: el veterinario asignado la debe confirmar (NOT-003). */
  public void citaSolicitada(Cita cita) {
    veterinarioDe(cita)
        .ifPresent(
            veterinario -> avisos.deCita(veterinario, cita.getId(), EventoAviso.CITA_SOLICITADA));
  }

  /** Solicitud de cancelación del cliente al veterinario asignado (NOT-003). */
  public void solicitudPendiente(Cita cita, SolicitudCancelacionCita solicitud) {
    veterinarioDe(cita)
        .ifPresent(
            veterinario ->
                avisos.deSolicitud(
                    veterinario, solicitud.getId(), EventoAviso.SOLICITUD_PENDIENTE));
  }

  /** Resultado de la solicitud al cliente que la pidió (NOT-004). */
  public void solicitudResuelta(SolicitudCancelacionCita solicitud) {
    avisos.deSolicitud(
        solicitud.getClienteKeycloakId(), solicitud.getId(), EventoAviso.SOLICITUD_RESUELTA);
  }

  private Optional<UUID> veterinarioDe(Cita cita) {
    long clinicaId = TenantContext.actual().orElseThrow();
    return catalogo.keycloakIdDeVeterinarioActivo(clinicaId, cita.getVeterinarioId());
  }
}
