package com.vetcat.citas.service;

import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.SolicitudCancelacionCita;
import com.vetcat.citas.repository.CitasDelClienteRepository;
import com.vetcat.citas.repository.SolicitudCancelacionCitaRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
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
      String motivo,
      boolean cancelacionSolicitada,
      String motivoRechazoCancelacion) {}

  private static final Set<String> VIVAS = Set.of("PENDIENTE", "CONFIRMADA");

  private final CitasDelClienteRepository citas;
  private final SolicitudCancelacionCitaRepository solicitudes;
  private final Clock reloj;

  public CitasDelClienteFachada(
      CitasDelClienteRepository citas,
      SolicitudCancelacionCitaRepository solicitudes,
      Clock reloj) {
    this.citas = citas;
    this.solicitudes = solicitudes;
    this.reloj = reloj;
  }

  /** Citas próximas y pasadas, de la más reciente a la más antigua. */
  public List<CitaDelCliente> deMascotas(Collection<Long> mascotaIds) {
    return mascotaIds.isEmpty() ? List.of() : aVistas(citas.deMascotas(mascotaIds));
  }

  /** Citas vivas que empiezan desde ahora, de la más próxima a la más lejana. */
  public List<CitaDelCliente> proximasDe(Collection<Long> mascotaIds) {
    return mascotaIds.isEmpty()
        ? List.of()
        : aVistas(citas.proximasDeMascotas(mascotaIds, reloj.instant()));
  }

  private List<CitaDelCliente> aVistas(List<Cita> encontradas) {
    // Vienen de la más antigua a la más reciente: queda la última de cada cita.
    Map<Long, SolicitudCancelacionCita> ultimas =
        solicitudes.findByCitaIdInOrderById(encontradas.stream().map(Cita::getId).toList()).stream()
            .collect(
                Collectors.toMap(
                    SolicitudCancelacionCita::getCitaId, s -> s, (anterior, nueva) -> nueva));
    return encontradas.stream().map(c -> aVista(c, ultimas.get(c.getId()))).toList();
  }

  /** La solicitud solo se muestra mientras la cita siga viva (AGE-008 y AGE-009). */
  private CitaDelCliente aVista(Cita c, SolicitudCancelacionCita ultima) {
    SolicitudCancelacionCita vigente = VIVAS.contains(c.getEstado()) ? ultima : null;
    return new CitaDelCliente(
        c.getId(),
        c.getMascotaId(),
        c.getInicio(),
        c.getFin(),
        c.getEstado(),
        c.getTipo(),
        c.getMotivo(),
        vigente != null && vigente.estaPendiente(),
        vigente != null && "RECHAZADA".equals(vigente.getEstado())
            ? vigente.getMotivoResolucion()
            : null);
  }
}
