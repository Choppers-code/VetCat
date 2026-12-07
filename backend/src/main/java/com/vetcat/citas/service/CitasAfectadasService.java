package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.CitaAfectadaResponse;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Citas futuras que habría que resolver antes de desactivar un consultorio o un veterinario, o de
 * cambiar un horario (CON-005 a CON-009). Solo lista: no cancela nada.
 */
@Service
@Transactional("tenantTransactionManager")
public class CitasAfectadasService {

  private final CitaRepository citas;
  private final CatalogoFachada catalogo;

  public CitasAfectadasService(CitaRepository citas, CatalogoFachada catalogo) {
    this.citas = citas;
    this.catalogo = catalogo;
  }

  /** Citas futuras activas del consultorio, en la zona de la clínica. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<CitaAfectadaResponse> deConsultorio(long consultorioId) {
    return lista(consultorioId, null);
  }

  /** Citas futuras activas del veterinario, en la zona de la clínica. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<CitaAfectadaResponse> deVeterinario(long veterinarioId) {
    return lista(null, veterinarioId);
  }

  private List<CitaAfectadaResponse> lista(Long consultorioId, Long veterinarioId) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(
                () -> new AgendaException(HttpStatus.FORBIDDEN, "La clínica no está disponible"));
    return citas.activasFuturas(Instant.now(), consultorioId, veterinarioId).stream()
        .map(
            cita ->
                new CitaAfectadaResponse(
                    cita.getId(),
                    cita.getMascotaId(),
                    cita.getVeterinarioId(),
                    cita.getConsultorioId(),
                    cita.getInicio().atZone(zona).toOffsetDateTime(),
                    cita.getFin().atZone(zona).toOffsetDateTime(),
                    cita.getEstado()))
        .toList();
  }
}
