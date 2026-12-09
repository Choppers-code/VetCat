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

  /**
   * Cartilla de la mascota desde la foto vigente de cada cabecera, sin versiones: una aplicación
   * corregida aparece una vez. Los grupos van por su aplicación más reciente y, dentro del grupo,
   * fecha e id descendentes (VAC-005).
   */
  @Query(
      value =
          """
          SELECT a.*
          FROM vacuna_aplicada a
          WHERE a.mascota_id = :mascotaId
          ORDER BY max(a.fecha_aplicacion) OVER (PARTITION BY a.vacuna_id) DESC,
                   a.vacuna_id, a.fecha_aplicacion DESC, a.id DESC
          """,
      nativeQuery = true)
  List<VacunaAplicada> cartillaDe(@Param("mascotaId") long mascotaId);

  /**
   * Dosis vigente de cada mascota y vacuna cuya fecha efectiva cae hasta el límite: la aplicación
   * más reciente reemplaza a las anteriores (VAC-007). No mira mascotas ni propietarios; su
   * actividad la comprueba el servicio por sus fachadas.
   */
  @Query(
      value =
          """
          SELECT d.id AS aplicacionId, d.mascota_id AS mascotaId, d.vacuna_id AS vacunaId,
                 v.nombre AS vacunaNombre, d.proxima_dosis AS proximaDosis
          FROM (
              SELECT DISTINCT ON (a.mascota_id, a.vacuna_id)
                     a.id, a.mascota_id, a.vacuna_id, a.proxima_dosis
              FROM vacuna_aplicada a
              ORDER BY a.mascota_id, a.vacuna_id, a.fecha_aplicacion DESC, a.id DESC
          ) d
          JOIN vacuna_catalogo v ON v.id = d.vacuna_id
          WHERE d.proxima_dosis <= :limite
          ORDER BY d.proxima_dosis, d.mascota_id, d.vacuna_id
          """,
      nativeQuery = true)
  List<FilaAlerta> dosisPorVencer(@Param("limite") LocalDate limite);

  /** Una fila de alerta: la aplicación vigente, su mascota y vacuna y la próxima dosis. */
  interface FilaAlerta {

    Long getAplicacionId();

    Long getMascotaId();

    Long getVacunaId();

    String getVacunaNombre();

    LocalDate getProximaDosis();
  }

  /** Dosis aplicadas de una vacuna en el rango, para el reporte (REP-003). */
  interface ConteoDosisPorVacuna {

    Long getVacunaId();

    String getNombre();

    Long getDosis();
  }

  /**
   * Carnet de la mascota desde la foto vigente de cada cabecera, con el nombre del catálogo y sin
   * mirar versiones: una aplicación corregida aparece una vez y con su fecha vigente (VAC-005).
   * Agrupado por vacuna, cada grupo de la aplicación más reciente a la más antigua y los grupos del
   * más reciente al más antiguo.
   */
  @Query(
      value =
          """
          SELECT a.vacuna_id AS vacunaId, v.nombre AS vacunaNombre,
                 a.fecha_aplicacion AS fechaAplicacion, a.proxima_dosis AS proximaDosis
          FROM vacuna_aplicada a
          JOIN vacuna_catalogo v ON v.id = a.vacuna_id
          WHERE a.mascota_id = :mascotaId
          ORDER BY max(a.fecha_aplicacion) OVER (PARTITION BY a.vacuna_id) DESC,
                   a.vacuna_id, a.fecha_aplicacion DESC, a.id DESC
          """,
      nativeQuery = true)
  List<FilaDelCarnet> carnetDe(@Param("mascotaId") long mascotaId);

  /** Fila del carnet: cabecera vigente con el nombre de su vacuna. */
  interface FilaDelCarnet {

    Long getVacunaId();

    String getVacunaNombre();

    LocalDate getFechaAplicacion();

    LocalDate getProximaDosis();
  }
}
