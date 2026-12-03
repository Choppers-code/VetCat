package com.vetcat.expediente.repository;

import com.vetcat.expediente.entity.ConsultaVersion;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Diagnósticos, tratamientos, notas y medicamentos de una versión. Solo se insertan ; la base
 * impide cualquier otro cambio.
 */
public interface ContenidoRepository extends Repository<ConsultaVersion, Long> {

  @Modifying
  @Query(
      value = "INSERT INTO diagnostico (version_id, texto) VALUES (:version, :texto)",
      nativeQuery = true)
  void agregarDiagnostico(@Param("version") long version, @Param("texto") String texto);

  @Modifying
  @Query(
      value = "INSERT INTO tratamiento (version_id, texto) VALUES (:version, :texto)",
      nativeQuery = true)
  void agregarTratamiento(@Param("version") long version, @Param("texto") String texto);

  @Modifying
  @Query(
      value = "INSERT INTO nota (version_id, texto) VALUES (:version, :texto)",
      nativeQuery = true)
  void agregarNota(@Param("version") long version, @Param("texto") String texto);

  @Modifying
  @Query(
      value =
          "INSERT INTO receta_medicamento (version_id, orden, nombre, dosis, frecuencia,"
              + " duracion, indicaciones)"
              + " VALUES (:version, :orden, :nombre, :dosis, :frecuencia, :duracion,"
              + " :indicaciones)",
      nativeQuery = true)
  void agregarMedicamento(
      @Param("version") long version,
      @Param("orden") int orden,
      @Param("nombre") String nombre,
      @Param("dosis") String dosis,
      @Param("frecuencia") String frecuencia,
      @Param("duracion") String duracion,
      @Param("indicaciones") String indicaciones);
}
