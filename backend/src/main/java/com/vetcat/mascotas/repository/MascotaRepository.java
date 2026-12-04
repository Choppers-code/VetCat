package com.vetcat.mascotas.repository;

import com.vetcat.mascotas.entity.Mascota;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Mascotas de la clínica activa. */
public interface MascotaRepository extends JpaRepository<Mascota, Long> {

  /** Las bajas lógicas no cuentan para el límite del plan (PLA-003). */
  long countByActivoTrue();

  /**
   * Serializa las altas de la clínica con un candado consultivo del esquema. El candado dura lo que
   * la transacción del alta, así que dos peticiones no pueden contar a la vez y pasar del límite.
   */
  @Query(
      value = "SELECT pg_advisory_xact_lock(hashtext(current_schema())::bigint)",
      nativeQuery = true)
  Object bloquearAltas();

  List<Mascota> findByPropietarioIdAndActivoTrueOrderByNombreAscIdAsc(Long propietarioId);

  List<Mascota> findByPropietarioIdInAndActivoTrueOrderByNombreAscIdAsc(
      Collection<Long> propietarioIds);

  @Modifying(flushAutomatically = true, clearAutomatically = true)
  @Query(
      """
      UPDATE Mascota m SET m.activo = :activo, m.actualizadoEn = :ahora
      WHERE m.id = :id AND m.activo <> :activo
      """)
  void cambiarActivo(
      @Param("id") long id, @Param("activo") boolean activo, @Param("ahora") Instant ahora);

  @Modifying(flushAutomatically = true, clearAutomatically = true)
  @Query("UPDATE Mascota m SET m.pesoKg = :peso, m.actualizadoEn = :ahora WHERE m.id = :id")
  void cambiarPeso(
      @Param("id") long id,
      @Param("peso") java.math.BigDecimal peso,
      @Param("ahora") Instant ahora);

  /** Nombre que contiene el texto, sin acentos ni mayúsculas y sin comodines. */
  String COINCIDE =
      """
      FROM mascota
      WHERE (:incluirInactivos OR activo)
        AND strpos(ext.unaccent(lower(nombre)), ext.unaccent(lower(:texto))) > 0
      """;

  @Query(value = "SELECT count(*) " + COINCIDE, nativeQuery = true)
  long contarCoincidencias(
      @Param("texto") String texto, @Param("incluirInactivos") boolean incluirInactivos);

  @Query(
      value =
          "SELECT * "
              + COINCIDE
              + " ORDER BY ext.unaccent(lower(nombre)), id LIMIT :limite OFFSET :desde",
      nativeQuery = true)
  List<Mascota> coincidencias(
      @Param("texto") String texto,
      @Param("incluirInactivos") boolean incluirInactivos,
      @Param("desde") long desde,
      @Param("limite") int limite);
}
