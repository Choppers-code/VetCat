package com.vetcat.vacunas.repository;

import com.vetcat.vacunas.entity.VacunaAplicada;
import jakarta.persistence.LockModeType;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Aplicaciones de la clínica activa; el esquema lo fija el search_path del tenant. */
public interface VacunaAplicadaRepository extends JpaRepository<VacunaAplicada, Long> {

  /** Candado exclusivo: serializa a quien corrige la misma aplicación. */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("SELECT a FROM VacunaAplicada a WHERE a.id = :id")
  Optional<VacunaAplicada> bloquear(@Param("id") long id);

  /**
   * Dosis por vacuna en el rango, de más a menos dosis y luego por nombre (REP-003). Cuenta
   * cabeceras: cada aplicación una vez, en su fecha vigente, sin mirar mascotas ni versiones.
   */
  @Query(
      value =
          """
          SELECT a.vacuna_id AS vacunaId, v.nombre AS nombre, count(*) AS dosis
          FROM vacuna_aplicada a
          JOIN vacuna_catalogo v ON v.id = a.vacuna_id
          WHERE a.fecha_aplicacion >= :desde AND a.fecha_aplicacion <= :hasta
          GROUP BY a.vacuna_id, v.nombre
          ORDER BY count(*) DESC, v.nombre ASC
          """,
      nativeQuery = true)
  List<ConteoDosisPorVacuna> contarDosisPorVacuna(
      @Param("desde") LocalDate desde, @Param("hasta") LocalDate hasta);

  /** Dosis aplicadas de una vacuna en el rango, para el reporte (REP-003). */
  interface ConteoDosisPorVacuna {

    Long getVacunaId();

    String getNombre();

    Long getDosis();
  }
}
