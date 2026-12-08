package com.vetcat.notificaciones.service;

import com.vetcat.notificaciones.NotificacionesProperties;
import com.vetcat.notificaciones.dto.NotificacionDtos.BandejaResponse;
import com.vetcat.notificaciones.dto.NotificacionDtos.ContadorResponse;
import com.vetcat.notificaciones.repository.NotificacionRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Bandeja por usuario y clínica: listar, contar y marcar leído (NOT-005). */
@Service
@Transactional("tenantTransactionManager")
@PreAuthorize("hasAnyRole('cliente', 'veterinario')")
public class NotificacionesService {

  private final NotificacionRepository notificaciones;
  private final NotificacionesProperties propiedades;
  private final Clock reloj;

  public NotificacionesService(
      NotificacionRepository notificaciones, NotificacionesProperties propiedades, Clock reloj) {
    this.notificaciones = notificaciones;
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public BandejaResponse bandeja(Jwt identidad, int limite) {
    UUID usuario = usuario(identidad);
    Instant desde = limiteDeRetencion();
    return new BandejaResponse(
        notificaciones.listar(usuario, desde, limite),
        notificaciones.contarNoLeidas(usuario, desde));
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ContadorResponse contador(Jwt identidad) {
    return new ContadorResponse(
        notificaciones.contarNoLeidas(usuario(identidad), limiteDeRetencion()));
  }

  public void marcarLeida(long id, Jwt identidad) {
    if (!notificaciones.marcarLeida(id, usuario(identidad), limiteDeRetencion(), reloj.instant())) {
      throw new NotificacionException(HttpStatus.NOT_FOUND, "El aviso no existe en tu bandeja");
    }
  }

  public ContadorResponse marcarTodasLeidas(Jwt identidad) {
    notificaciones.marcarTodasLeidas(usuario(identidad), limiteDeRetencion(), reloj.instant());
    return new ContadorResponse(0);
  }

  private Instant limiteDeRetencion() {
    return reloj.instant().minus(propiedades.retencion());
  }

  private static UUID usuario(Jwt identidad) {
    try {
      return UUID.fromString(identidad.getSubject());
    } catch (IllegalArgumentException | NullPointerException excepcion) {
      throw new NotificacionException(
          HttpStatus.UNPROCESSABLE_CONTENT, "El usuario de la sesión no es válido");
    }
  }
}
