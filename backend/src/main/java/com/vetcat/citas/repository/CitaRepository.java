package com.vetcat.citas.repository;

import com.vetcat.citas.entity.Cita;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface CitaRepository extends JpaRepository<Cita, Long> {

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("SELECT c FROM Cita c WHERE c.id = :id")
  Optional<Cita> findForUpdateById(@Param("id") Long id);

  @Query(
      value =
          """
          SELECT EXISTS (
              SELECT 1 FROM consulta
              WHERE cita_id = :citaId
                AND mascota_id = :mascotaId
                AND veterinario_keycloak_id = :veterinarioId
                AND estado = 'CERRADA'
          )
          """,
      nativeQuery = true)
  boolean tieneConsultaCerrada(
      @Param("citaId") Long citaId,
      @Param("mascotaId") Long mascotaId,
      @Param("veterinarioId") UUID veterinarioId);

  @Modifying
  @Query(
      value =
          """
          INSERT INTO auditoria (actor_keycloak_id, accion, entidad, entidad_id)
          VALUES (:actor, :accion, 'cita', :citaId)
          """,
      nativeQuery = true)
  void registrarCambio(
      @Param("citaId") Long citaId, @Param("accion") String accion, @Param("actor") UUID actor);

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
