package com.vetcat.citas.repository;

import com.vetcat.citas.entity.Cita;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/** Lecturas de citas para el portal del cliente; no escribe nada. */
public interface CitasDelClienteRepository extends Repository<Cita, Long> {

  /** Todas las citas de las mascotas, de la más reciente a la más antigua. */
  @Query("SELECT c FROM Cita c WHERE c.mascotaId IN :mascotaIds ORDER BY c.inicio DESC, c.id DESC")
  List<Cita> deMascotas(@Param("mascotaIds") Collection<Long> mascotaIds);

  /** Las que siguen vivas y empiezan desde el instante, de la más próxima a la más lejana. */
  @Query(
      """
      SELECT c FROM Cita c
      WHERE c.mascotaId IN :mascotaIds
        AND c.estado IN ('PENDIENTE', 'CONFIRMADA')
        AND c.inicio >= :desde
      ORDER BY c.inicio, c.id
      """)
  List<Cita> proximasDeMascotas(
      @Param("mascotaIds") Collection<Long> mascotaIds, @Param("desde") Instant desde);
}
