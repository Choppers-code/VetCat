package com.vetcat.citas.repository;

import com.vetcat.citas.entity.SolicitudCancelacionCita;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SolicitudCancelacionCitaRepository
    extends JpaRepository<SolicitudCancelacionCita, Long> {

  Optional<SolicitudCancelacionCita> findByCitaIdAndEstado(Long citaId, String estado);

  /**
   * La solicitud más reciente de la cita. Una cita puede tener varias (una rechazada y después
   * otra), pero solo una pendiente, y la pendiente siempre es la última.
   */
  Optional<SolicitudCancelacionCita> findFirstByCitaIdOrderByIdDesc(Long citaId);

  /** Las solicitudes de varias citas, de la más antigua a la más reciente. */
  List<SolicitudCancelacionCita> findByCitaIdInOrderById(Collection<Long> citaIds);

  /**
   * Solicitudes pendientes de las citas del veterinario, de la cita más próxima a la más lejana.
   */
  @Query(
      """
      SELECT s FROM SolicitudCancelacionCita s, Cita c
      WHERE c.id = s.citaId AND s.estado = 'PENDIENTE' AND c.veterinarioId = :veterinarioId
      ORDER BY c.inicio, s.id
      """)
  List<SolicitudCancelacionCita> pendientesDelVeterinario(
      @Param("veterinarioId") Long veterinarioId);
}
