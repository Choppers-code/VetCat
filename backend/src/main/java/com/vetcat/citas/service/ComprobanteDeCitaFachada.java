package com.vetcat.citas.service;

import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import java.time.Instant;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Datos de una cita para su comprobante (AGE-015), sin motivo ni otro dato clínico. No decide la
 * propiedad: la comprueba el portal.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class ComprobanteDeCitaFachada {

  /** {@code consultorio} es nulo en una cita a domicilio. */
  public record DatosDeCita(
      long mascotaId, long veterinarioId, String consultorio, Instant inicio, String estado) {}

  private final CitaRepository citas;
  private final ConsultorioRepository consultorios;

  public ComprobanteDeCitaFachada(CitaRepository citas, ConsultorioRepository consultorios) {
    this.citas = citas;
    this.consultorios = consultorios;
  }

  public Optional<DatosDeCita> datos(long citaId) {
    return citas.findById(citaId).map(this::aDatos);
  }

  private DatosDeCita aDatos(Cita cita) {
    String consultorio =
        cita.getConsultorioId() == null
            ? null
            : consultorios
                .findById(cita.getConsultorioId())
                .map(Consultorio::getNombre)
                .orElse(null);
    return new DatosDeCita(
        cita.getMascotaId(),
        cita.getVeterinarioId(),
        consultorio,
        cita.getInicio(),
        cita.getEstado());
  }
}
