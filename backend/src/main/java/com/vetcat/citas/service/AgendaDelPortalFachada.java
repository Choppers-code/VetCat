package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lo que el portal necesita para pedir una cita (AGE-017). El cliente no elige consultorio: cada
 * franja trae el primero que está libre. No decide permisos: los comprueba el portal.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class AgendaDelPortalFachada {

  public record Veterinario(long id, String nombre) {}

  public record Franja(OffsetDateTime inicio, OffsetDateTime fin, long consultorioId) {}

  private final DisponibilidadService disponibilidad;
  private final ConsultorioRepository consultorios;
  private final CatalogoFachada catalogo;

  public AgendaDelPortalFachada(
      DisponibilidadService disponibilidad,
      ConsultorioRepository consultorios,
      CatalogoFachada catalogo) {
    this.disponibilidad = disponibilidad;
    this.consultorios = consultorios;
    this.catalogo = catalogo;
  }

  public List<Veterinario> veterinarios() {
    return catalogo.veterinariosActivos(clinicaActiva()).stream()
        .map(veterinario -> new Veterinario(veterinario.id(), veterinario.nombre()))
        .toList();
  }

  public List<Franja> franjas(LocalDate fecha, long veterinarioId, int duracionMinutos) {
    Map<OffsetDateTime, Franja> porInicio = new TreeMap<>();
    consultorios.findAll().stream()
        .filter(Consultorio::isActivo)
        .sorted(Comparator.comparing(Consultorio::getId))
        .forEach(
            consultorio ->
                disponibilidad
                    .libres(fecha, veterinarioId, consultorio.getId(), duracionMinutos)
                    .forEach(
                        libre ->
                            porInicio.putIfAbsent(
                                libre.inicio(),
                                new Franja(libre.inicio(), libre.fin(), consultorio.getId()))));
    return List.copyOf(porInicio.values());
  }

  private static long clinicaActiva() {
    return TenantContext.actual()
        .orElseThrow(
            () ->
                new AgendaException(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
  }
}
