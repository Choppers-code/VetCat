package com.vetcat.citas.repository;

import com.vetcat.citas.dto.CitaAgendaFila;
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

  /**
   * Cita con los nombres que muestra la agenda: mascota, propietario, consultorio y la persona
   * veterinaria de la clínica indicada (catalogo.usuario_clinica.nombre, V12).
   */
  String CON_NOMBRES =
      """
      SELECT c.id AS "id",
             c.mascota_id AS "mascotaId",
             m.nombre AS "mascotaNombre",
             p.id AS "propietarioId",
             p.nombre AS "propietarioNombre",
             c.veterinario_id AS "veterinarioId",
             uc.keycloak_id AS "veterinarioKeycloakId",
             uc.nombre AS "veterinarioNombre",
             c.tipo AS "tipo",
             c.consultorio_id AS "consultorioId",
             co.nombre AS "consultorioNombre",
             c.direccion AS "direccion",
             c.inicio AS "inicio",
             c.fin AS "fin",
             c.estado AS "estado",
             c.motivo AS "motivo",
             c.reprogramada_de AS "reprogramadaDe"
      FROM cita c
      JOIN mascota m ON m.id = c.mascota_id
      JOIN propietario p ON p.id = m.propietario_id
      LEFT JOIN consultorio co ON co.id = c.consultorio_id
      LEFT JOIN catalogo.usuario_clinica uc
        ON uc.id = c.veterinario_id
       AND uc.clinica_id = :clinicaId
       AND uc.rol = 'veterinario'
      """;

  @Query(value = CON_NOMBRES + " WHERE c.id = :id", nativeQuery = true)
  Optional<CitaAgendaFila> buscarEnAgenda(@Param("clinicaId") long clinicaId, @Param("id") long id);

  @Query(
      value =
          CON_NOMBRES
              + """
              WHERE c.inicio >= :desde AND c.inicio < :hasta
                AND (:veterinarioId IS NULL OR c.veterinario_id = :veterinarioId)
                AND (:consultorioId IS NULL OR c.consultorio_id = :consultorioId)
              ORDER BY c.inicio, c.id
              """,
      nativeQuery = true)
  List<CitaAgendaFila> buscarAgenda(
      @Param("clinicaId") long clinicaId,
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("veterinarioId") Long veterinarioId,
      @Param("consultorioId") Long consultorioId);

  /** Las mismas filas de la agenda, por identificador; las usa la bandeja de cancelaciones. */
  @Query(value = CON_NOMBRES + "WHERE c.id IN (:ids) ORDER BY c.inicio, c.id", nativeQuery = true)
  List<CitaAgendaFila> buscarAgendaPorIds(
      @Param("clinicaId") long clinicaId, @Param("ids") Collection<Long> ids);

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("SELECT c FROM Cita c WHERE c.id = :id")
  Optional<Cita> findForUpdateById(@Param("id") Long id);

  /** Citas activas futuras de un consultorio, de un veterinario o de ambos (CON-005 a CON-009). */
  @Query(
      """
      select c from Cita c
      where c.estado in ('PENDIENTE', 'CONFIRMADA')
        and c.inicio > :ahora
        and (:consultorioId is null or c.consultorioId = :consultorioId)
        and (:veterinarioId is null or c.veterinarioId = :veterinarioId)
      order by c.inicio
      """)
  List<Cita> activasFuturas(
      @Param("ahora") Instant ahora,
      @Param("consultorioId") Long consultorioId,
      @Param("veterinarioId") Long veterinarioId);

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

  /** Conteo por estado para el reporte de citas (REP-001). */
  interface ConteoPorEstado {

    String getEstado();

    Long getCitas();
  }

  /** Conteo por veterinario para el reporte de citas (REP-001). */
  interface ConteoPorVeterinario {

    Long getVeterinarioId();

    Long getCitas();
  }

  @Query(
      value =
          """
          SELECT estado AS estado, count(*) AS citas
          FROM cita
          WHERE inicio >= :desde AND inicio < :hasta
            AND (CAST(:veterinarioId AS bigint) IS NULL
                 OR veterinario_id = CAST(:veterinarioId AS bigint))
          GROUP BY estado
          """,
      nativeQuery = true)
  List<ConteoPorEstado> contarPorEstado(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("veterinarioId") Long veterinarioId);

  @Query(
      value =
          """
          SELECT veterinario_id AS veterinarioId, count(*) AS citas
          FROM cita
          WHERE inicio >= :desde AND inicio < :hasta
            AND (CAST(:veterinarioId AS bigint) IS NULL
                 OR veterinario_id = CAST(:veterinarioId AS bigint))
          GROUP BY veterinario_id
          ORDER BY count(*) DESC
          """,
      nativeQuery = true)
  List<ConteoPorVeterinario> contarPorVeterinario(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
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

  /** Citas canceladas por uno o varios bloqueos, para el detalle de CON-009. */
  List<Cita> findByBloqueoIdInOrderByInicio(Collection<Long> bloqueoIds);
}
