package com.vetcat.notificaciones.service;

import com.vetcat.notificaciones.repository.NotificacionRepository;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Avisos de dominio de la agenda y de vacunas (NOT-001 a NOT-004 y NOT-007) con texto de bandeja y
 * referencia interna.
 *
 * <p>Se escriben en la misma transacción que el cambio que los provoca: o quedan los dos o ninguno.
 * Se eligió esa consistencia porque un aviso que sobrevive a un cambio revertido miente al usuario,
 * y un cambio sin aviso pierde el aviso para siempre; por eso un fallo del aviso revierte el
 * cambio, que el usuario puede reintentar.
 */
@Service
public class AvisosFachada {

  private final NotificacionRepository notificaciones;

  public AvisosFachada(NotificacionRepository notificaciones) {
    this.notificaciones = notificaciones;
  }

  /** Aviso de una cita; la referencia es su id y el destino valida al abrirse. */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public boolean deCita(UUID destinatario, long citaId, EventoAviso evento, DetalleAviso detalle) {
    return notificaciones.crearSiFalta(
        destinatario,
        evento.tipo(),
        evento.titulo(),
        evento.texto(detalle),
        "cita",
        citaId,
        evento.clave(citaId));
  }

  /** Aviso de una solicitud de cancelación; una sola por solicitud y evento (NOT-004). */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public boolean deSolicitud(
      UUID destinatario, long solicitudId, EventoAviso evento, DetalleAviso detalle) {
    return notificaciones.crearSiFalta(
        destinatario,
        evento.tipo(),
        evento.titulo(),
        evento.texto(detalle),
        "solicitud_cancelacion",
        solicitudId,
        evento.clave(solicitudId));
  }

  /**
   * Recordatorio de la próxima dosis de una mascota al cliente vinculado (NOT-007). La clave es la
   * aplicación de la dosis: un reintento no duplica el aviso y una dosis nueva sí genera otro. El
   * texto es general; la bandeja no lleva nombre de mascota, vacuna ni fecha.
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public boolean deRecordatorioDeVacuna(UUID destinatario, long mascotaId, long aplicacionId) {
    EventoAviso evento = EventoAviso.VACUNA_PROXIMA_DOSIS;
    return notificaciones.crearSiFalta(
        destinatario,
        evento.tipo(),
        evento.titulo(),
        evento.texto(null),
        "mascota",
        mascotaId,
        evento.clave(aplicacionId));
  }
}
