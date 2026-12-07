package com.vetcat.vacunas.service;

import com.vetcat.vacunas.repository.VacunaAplicadaRepository;
import java.time.LocalDate;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Puerta de solo lectura del historial de vacunas para los reportes (REP-003). */
@Service
public class VacunacionFachada {

  /** Dosis aplicadas de una vacuna en el rango; solo conteos, sin datos de mascota ni dueño. */
  public record DosisPorVacuna(long vacunaId, String nombre, long dosis) {}

  private final VacunaAplicadaRepository aplicaciones;

  public VacunacionFachada(VacunaAplicadaRepository aplicaciones) {
    this.aplicaciones = aplicaciones;
  }

  /**
   * Dosis por vacuna en el rango, de más a menos dosis y luego por nombre. Cuenta cada aplicación
   * una vez, por la fecha vigente de su cabecera (FR-007); una vacuna sin dosis en el rango no
   * aparece.
   */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<DosisPorVacuna> dosisPorVacuna(LocalDate desde, LocalDate hasta) {
    return aplicaciones.contarDosisPorVacuna(desde, hasta).stream()
        .map(fila -> new DosisPorVacuna(fila.getVacunaId(), fila.getNombre(), fila.getDosis()))
        .toList();
  }
}
