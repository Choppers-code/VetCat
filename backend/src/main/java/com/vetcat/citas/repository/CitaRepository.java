package com.vetcat.citas.repository;

import com.vetcat.citas.entity.Cita;
import java.time.Instant;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CitaRepository extends JpaRepository<Cita, Long> {

  @Query(
      """
      select c from Cita c
      where c.estado <> 'CANCELADA'
        and c.inicio < :hasta and c.fin > :desde
        and (c.consultorioId = :consultorioId or c.veterinarioId = :veterinarioId)
      order by c.inicio
      """)
  List<Cita> buscarOcupadas(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("consultorioId") Long consultorioId,
      @Param("veterinarioId") Long veterinarioId);
}
