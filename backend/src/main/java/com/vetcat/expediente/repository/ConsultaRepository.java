package com.vetcat.expediente.repository;

import com.vetcat.expediente.entity.Consulta;
import jakarta.persistence.LockModeType;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Consultas de la clínica activa; el esquema lo fija el {@code search_path}. */
public interface ConsultaRepository extends JpaRepository<Consulta, Long> {

  /** Candado exclusivo: serializa a quien guarda o cierra la misma consulta. */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("SELECT c FROM Consulta c WHERE c.id = :id")
  Optional<Consulta> bloquear(@Param("id") long id);

  Optional<Consulta> findByCitaId(Long citaId);

  /** Fila del historial: cabecera con el motivo y los diagnósticos de su última versión. */
  interface Resumen {
    Long getId();

    Long getCitaId();

    Instant getAbiertaEn();

    UUID getVeterinarioKeycloakId();

    String getMotivo();

    String getDiagnostico();
  }

  @Query(
      value =
          """
          SELECT c.id AS "id", c.cita_id AS "citaId", c.abierta_en AS "abiertaEn",
                 c.veterinario_keycloak_id AS "veterinarioKeycloakId", v.motivo AS "motivo",
                 (SELECT string_agg(d.texto, '; ' ORDER BY d.id)
                    FROM diagnostico d WHERE d.version_id = v.id) AS "diagnostico"
          FROM consulta c
          LEFT JOIN consulta_version v ON v.consulta_id = c.id
               AND v.numero = (SELECT max(numero) FROM consulta_version WHERE consulta_id = c.id)
          WHERE c.mascota_id = :mascota
          ORDER BY c.abierta_en DESC, c.id DESC
          LIMIT :limite OFFSET :desde
          """,
      nativeQuery = true)
  List<Resumen> historial(
      @Param("mascota") long mascota, @Param("limite") int limite, @Param("desde") long desde);

  long countByMascotaId(Long mascotaId);

  /**
   * Peso de la última versión de la consulta cerrada más reciente de la mascota que lo capturó.
   * Corregir una consulta antigua no cambia la ficha si otra posterior tiene peso (PRO-006).
   */
  @Query(
      value =
          """
          SELECT v.peso_kg
          FROM consulta c
          JOIN consulta_version v ON v.consulta_id = c.id
               AND v.numero = (SELECT max(numero) FROM consulta_version WHERE consulta_id = c.id)
          WHERE c.mascota_id = :mascota AND c.estado = 'CERRADA' AND v.peso_kg IS NOT NULL
          ORDER BY c.abierta_en DESC, c.id DESC
          LIMIT 1
          """,
      nativeQuery = true)
  Optional<BigDecimal> pesoMasReciente(@Param("mascota") long mascota);

  /** Consultas de la mascota en ese estado, la más reciente primero. */
  java.util.List<Consulta> findByMascotaIdAndEstadoOrderByAbiertaEnDescIdDesc(
      Long mascotaId, String estado);
}
