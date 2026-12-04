package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Puerta de la agenda para el expediente: toma una cita para abrir su consulta y la marca atendida
 * al cerrarla. Corre siempre dentro de la transacción de quien llama, con la cita bloqueada.
 */
@Service
public class CitasFachada {

  /** Datos de la cita que el expediente necesita para abrir la consulta. */
  public record CitaParaConsulta(long mascotaId, String motivo) {}

  private final CitaRepository citas;
  private final CatalogoFachada catalogo;

  public CitasFachada(CitaRepository citas, CatalogoFachada catalogo) {
    this.citas = citas;
    this.catalogo = catalogo;
  }

  /**
   * Toma la cita del veterinario para abrir su consulta; una {@code PENDIENTE} se confirma antes
   * (AGE-011).
   *
   * @throws AgendaException 404 si no existe en la clínica, 403 si es de otro veterinario, 409 si
   *     no está pendiente ni confirmada
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public CitaParaConsulta tomarParaConsulta(long citaId, UUID veterinario) {
    Cita cita = bloquear(citaId);
    UUID asignado =
        catalogo
            .keycloakIdDeVeterinarioActivo(clinica(), cita.getVeterinarioId())
            .orElseThrow(() -> new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la cita"));
    if (!asignado.equals(veterinario)) {
      throw new AgendaException(
          HttpStatus.FORBIDDEN, "Un veterinario solo puede atender las citas de su agenda");
    }
    if ("PENDIENTE".equals(cita.getEstado())) {
      cita.cambiarEstado("CONFIRMADA");
      citas.registrarCambio(citaId, "CITA_CONFIRMADA", veterinario);
    } else if (!"CONFIRMADA".equals(cita.getEstado())) {
      throw new AgendaException(
          HttpStatus.CONFLICT,
          "La cita no admite una consulta desde el estado " + cita.getEstado());
    }
    return new CitaParaConsulta(cita.getMascotaId(), cita.getMotivo());
  }

  /**
   * Marca atendida la cita de una consulta que se cierra, en la misma transacción.
   *
   * @throws AgendaException 409 si la cita ya no está confirmada
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void marcarAtendida(long citaId, UUID actor) {
    Cita cita = bloquear(citaId);
    if (!"CONFIRMADA".equals(cita.getEstado())) {
      throw new AgendaException(
          HttpStatus.CONFLICT, "La consulta no se puede cerrar: la cita está " + cita.getEstado());
    }
    cita.cambiarEstado("ATENDIDA");
    citas.registrarCambio(citaId, "CITA_ATENDIDA", actor);
  }

  /** Citas por estado en el rango, para el reporte de citas (REP-001). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Map<String, Long> conteosPorEstado(Instant desde, Instant hasta, Long veterinarioId) {
    Map<String, Long> conteo = new LinkedHashMap<>();
    for (CitaRepository.ConteoPorEstado fila : citas.contarPorEstado(desde, hasta, veterinarioId)) {
      conteo.put(fila.getEstado(), fila.getCitas());
    }
    return conteo;
  }

  /** Citas por veterinario en el rango, de mayor a menor (REP-001). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Map<Long, Long> conteosPorVeterinario(Instant desde, Instant hasta, Long veterinarioId) {
    Map<Long, Long> conteo = new LinkedHashMap<>();
    for (CitaRepository.ConteoPorVeterinario fila :
        citas.contarPorVeterinario(desde, hasta, veterinarioId)) {
      conteo.put(fila.getVeterinarioId(), fila.getCitas());
    }
    return conteo;
  }

  private Cita bloquear(long citaId) {
    return citas
        .findForUpdateById(citaId)
        .orElseThrow(() -> new AgendaException(HttpStatus.NOT_FOUND, "No se encontró la cita"));
  }

  private static long clinica() {
    return TenantContext.actual().orElseThrow();
  }
}
