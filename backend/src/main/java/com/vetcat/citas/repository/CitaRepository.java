package com.vetcat.citas.repository;

import com.vetcat.citas.entity.Cita;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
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

  long countByClienteKeycloakIdAndEstadoAndOrigen(
      java.util.UUID clienteKeycloakId, String estado, String origen);

  @Query(
      value =
          """
          SELECT 1 FROM pg_advisory_xact_lock(
              hashtextextended(current_schema() || ':cliente:' || CAST(:cliente AS text), 0))
          """,
      nativeQuery = true)
  Integer bloquearLimitePendientes(@Param("cliente") java.util.UUID cliente);

  @Query(
      """
      select c from Cita c
      where c.estado in ('PENDIENTE','CONFIRMADA')
        and c.inicio < :fin and c.fin > :inicio
        and (:consultorioId is null or c.consultorioId = :consultorioId)
        and (:veterinarioId is null or c.veterinarioId = :veterinarioId)
      """)
  List<Cita> buscarActivasSolapadas(
      @Param("inicio") Instant inicio,
      @Param("fin") Instant fin,
      @Param("consultorioId") Long consultorioId,
      @Param("veterinarioId") Long veterinarioId);

  Optional<Cita> findById(Long id);
}
