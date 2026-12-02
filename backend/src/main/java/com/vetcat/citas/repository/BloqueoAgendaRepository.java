package com.vetcat.citas.repository;

import com.vetcat.citas.entity.BloqueoAgenda;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface BloqueoAgendaRepository extends JpaRepository<BloqueoAgenda, Long> {

  @Query(
      """
      select b from BloqueoAgenda b
      where b.activo = true
        and b.inicio < :fin and b.fin > :inicio
        and (b.consultorioId = :consultorioId or b.veterinarioId = :veterinarioId)
      order by b.id
      """)
  List<BloqueoAgenda> buscarSolapados(
      @Param("consultorioId") Long consultorioId,
      @Param("veterinarioId") Long veterinarioId,
      @Param("inicio") Instant inicio,
      @Param("fin") Instant fin);

  @Query(
      """
      select b from BloqueoAgenda b
      where b.activo = true
        and b.inicio < :hasta and b.fin > :desde
        and (:consultorioId is null or b.consultorioId = :consultorioId)
        and (:veterinarioId is null or b.veterinarioId = :veterinarioId)
      order by b.inicio, b.id
      """)
  List<BloqueoAgenda> buscarActivos(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("consultorioId") Long consultorioId,
      @Param("veterinarioId") Long veterinarioId);

  Optional<BloqueoAgenda> findByIdAndActivoTrue(Long id);
}
