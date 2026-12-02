package com.vetcat.citas.service;

import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.mascotas.service.ConsultaCitasFuturas;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Aporta las citas de la agenda a la baja de propietarios y mascotas (PRO-004 y PRO-007). Corre en
 * la transacción de quien la llama, ya con el candado del propietario tomado.
 */
@Component
class CitasFuturasDeAgenda implements ConsultaCitasFuturas {

  private final CitaRepository citas;

  CitasFuturasDeAgenda(CitaRepository citas) {
    this.citas = citas;
  }

  @Override
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<CitaFutura> deMascotas(Set<Long> mascotaIds, Instant desde) {
    if (mascotaIds.isEmpty()) {
      return List.of();
    }
    return citas.activasDesde(mascotaIds, desde).stream()
        .map(cita -> new CitaFutura(cita.getId(), cita.getMascotaId(), cita.getInicio()))
        .toList();
  }
}
