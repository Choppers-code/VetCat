package com.vetcat.citas.repository;

import com.vetcat.citas.entity.Cita;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CitaRepository extends JpaRepository<Cita, Long> {

  /** Citas activas (pendientes o confirmadas) de las mascotas que empiezan desde el instante. */
  @Query(
      """
      SELECT c FROM Cita c
      WHERE c.mascotaId IN :mascotaIds
        AND c.estado IN ('PENDIENTE', 'CONFIRMADA')
        AND c.inicio >= :desde
      ORDER BY c.inicio, c.id
      """)
  List<Cita> activasDesde(
      @Param("mascotaIds") Collection<Long> mascotaIds, @Param("desde") Instant desde);
}
