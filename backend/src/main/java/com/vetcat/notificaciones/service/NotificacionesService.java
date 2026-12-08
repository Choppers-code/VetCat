package com.vetcat.notificaciones.service;

import com.vetcat.notificaciones.dto.NotificacionDtos.BandejaResponse;
import com.vetcat.notificaciones.dto.NotificacionDtos.ContadorResponse;
import com.vetcat.notificaciones.repository.NotificacionRepository;
import java.time.Clock;
import java.time.Duration;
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

  /** Retención de la bandeja: 90 días (NOT-006). */
  public static final Duration RETENCION = Duration.ofDays(90);

  private static final int LIMITE_MAXIMO = 100;

  private final NotificacionRepository notificaciones;
  private final Clock reloj;

  public NotificacionesService(NotificacionRepository notificaciones, Clock reloj) {
    this.notificaciones = notificaciones;
    this.reloj = reloj;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public BandejaResponse bandeja(Jwt identidad, int limite) {
    UUID usuario = usuario(identidad);
    Instant desde = limiteDeRetencion();
    return new BandejaResponse(
        notificaciones.listar(usuario, desde, Math.clamp(limite, 1, LIMITE_MAXIMO)),
        notificaciones.contarNoLeidas(usuario, desde));
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public ContadorResponse contador(Jwt identidad) {
    return new ContadorResponse(
        notificaciones.contarNoLeidas(usuario(identidad), limiteDeRetencion()));
  }

  public void marcarLeida(long id, Jwt identidad) {
    if (!notificaciones.marcarLeida(id, usuario(identidad), reloj.instant())) {
      throw new NotificacionException(HttpStatus.NOT_FOUND, "El aviso no existe en tu bandeja");
    }
  }

  public ContadorResponse marcarTodasLeidas(Jwt identidad) {
    notificaciones.marcarTodasLeidas(usuario(identidad), limiteDeRetencion(), reloj.instant());
    return new ContadorResponse(0);
  }

  private Instant limiteDeRetencion() {
    return reloj.instant().minus(RETENCION);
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
