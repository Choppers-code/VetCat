package com.vetcat.catalogo.repository;

import com.vetcat.catalogo.entity.Clinica;
import jakarta.persistence.LockModeType;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Acceso a las clínicas del catálogo global (unidad de persistencia sin multi-tenant). */
public interface ClinicaRepository extends JpaRepository<Clinica, Long> {

  /** Bloquea la fila de la clínica hasta el fin de la transacción, para serializar su personal. */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("select c from Clinica c where c.id = :id")
  Optional<Clinica> bloquearPorId(@Param("id") Long id);

  /** Plan vigente de la clínica; vacío si no tiene plan. */
  @Query(
      value =
          """
          SELECT p.id AS id, p.nombre AS nombre
          FROM catalogo.clinica c
          JOIN catalogo.plan p ON p.id = c.plan_id
          WHERE c.id = :clinicaId
          """,
      nativeQuery = true)
  Optional<PlanRow> planDeClinica(@Param("clinicaId") long clinicaId);

  /**
   * Clínicas activas cuya vigencia terminó antes de {@code limite} (PLA-007).
   *
   * <p>Una clínica sin pagos no tiene vigencia y no se suspende sola.
   */
  @Query(
      value =
          """
          SELECT c.*
          FROM catalogo.clinica c
          WHERE c.estado = 'ACTIVA'
            AND EXISTS (SELECT 1 FROM catalogo.pago_plan p WHERE p.clinica_id = c.id)
            AND (SELECT max(p.periodo_hasta) FROM catalogo.pago_plan p WHERE p.clinica_id = c.id)
                < :limite
          """,
      nativeQuery = true)
  List<Clinica> vencidasSegun(@Param("limite") LocalDate limite);

  /** Funciones incluidas en un plan. */
  @Query(
      value = "SELECT funcion FROM catalogo.plan_funcion WHERE plan_id = :planId",
      nativeQuery = true)
  List<String> funcionesDePlan(@Param("planId") long planId);

  /** Límites de un plan; un recurso sin fila no está limitado. */
  @Query(
      value =
          "SELECT recurso AS recurso, maximo AS maximo FROM catalogo.plan_limite WHERE plan_id = :planId",
      nativeQuery = true)
  List<LimiteRow> limitesDePlan(@Param("planId") long planId);
}
