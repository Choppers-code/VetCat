package com.vetcat.citas.service;

import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.repository.CitasDelClienteRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Puerta de la agenda para el portal del cliente (AGE-014 y POR-002): devuelve citas de las
 * mascotas que el portal ya comprobó que son del cliente. No decide la propiedad.
 */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class CitasDelClienteFachada {

  /** Lo que el cliente ve de una cita: nada de consultorio, dirección ni veterinario. */
  public record CitaDelCliente(
      long id,
      long mascotaId,
      Instant inicio,
      Instant fin,
      String estado,
      String tipo,
      String motivo) {}

  private final CitasDelClienteRepository citas;
  private final Clock reloj;

  public CitasDelClienteFachada(CitasDelClienteRepository citas, Clock reloj) {
    this.citas = citas;
    this.reloj = reloj;
  }

  /** Citas próximas y pasadas, de la más reciente a la más antigua. */
  public List<CitaDelCliente> deMascotas(Collection<Long> mascotaIds) {
    return mascotaIds.isEmpty()
        ? List.of()
        : citas.deMascotas(mascotaIds).stream().map(this::aVista).toList();
  }

  /** Citas vivas que empiezan desde ahora, de la más próxima a la más lejana. */
  public List<CitaDelCliente> proximasDe(Collection<Long> mascotaIds) {
    return mascotaIds.isEmpty()
        ? List.of()
        : citas.proximasDeMascotas(mascotaIds, reloj.instant()).stream().map(this::aVista).toList();
  }

  private CitaDelCliente aVista(Cita c) {
    return new CitaDelCliente(
        c.getId(),
        c.getMascotaId(),
        c.getInicio(),
        c.getFin(),
        c.getEstado(),
        c.getTipo(),
        c.getMotivo());
  }
}
