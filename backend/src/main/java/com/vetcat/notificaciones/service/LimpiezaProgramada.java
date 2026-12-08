package com.vetcat.notificaciones.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.notificaciones.NotificacionesProperties;
import com.vetcat.notificaciones.repository.NotificacionRepository;
import com.vetcat.tenancy.TenantContext;
import java.time.Clock;
import java.time.Instant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Limpieza diaria de la retención (NOT-006), clínica por clínica.
 *
 * <p>El tenant no se hereda del hilo: se toma de la lista del catálogo y se fija de forma explícita
 * para cada clínica, con su propia transacción. Un fallo en una clínica se registra y no corta la
 * limpieza de las demás.
 */
@Component
public class LimpiezaProgramada {

  private static final Logger LOG = LoggerFactory.getLogger(LimpiezaProgramada.class);

  private final NotificacionRepository notificaciones;
  private final CatalogoFachada catalogo;
  private final NotificacionesProperties propiedades;
  private final Clock reloj;

  public LimpiezaProgramada(
      NotificacionRepository notificaciones,
      CatalogoFachada catalogo,
      NotificacionesProperties propiedades,
      Clock reloj) {
    this.notificaciones = notificaciones;
    this.catalogo = catalogo;
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  @Scheduled(cron = "${vetcat.notificaciones.limpieza-cron:0 15 4 * * *}")
  public void corre() {
    int borradas = 0;
    for (long clinicaId : catalogo.clinicasActivas()) {
      try {
        borradas += limpiar(clinicaId);
      } catch (RuntimeException excepcion) {
        // Una clínica rota no impide limpiar las demás; el log no lleva datos de avisos.
        LOG.warn("Retención de notificaciones: falló la clínica {}", clinicaId, excepcion);
      }
    }
    if (borradas > 0) {
      LOG.info("Retención de notificaciones: {} aviso(s) borrados", borradas);
    }
  }

  /** Limpia un tenant explícito; nunca toma la clínica del hilo ni de un valor por defecto. */
  public int limpiar(long clinicaId) {
    Instant limite = reloj.instant().minus(propiedades.retencion());
    return TenantContext.ejecutar(clinicaId, () -> notificaciones.eliminarVencidas(limite));
  }
}
