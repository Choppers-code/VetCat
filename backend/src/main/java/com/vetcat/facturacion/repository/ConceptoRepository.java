package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.Concepto;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Catálogo de conceptos de la clínica (FAC-001). */
public interface ConceptoRepository extends JpaRepository<Concepto, Long> {

  List<Concepto> findByActivoTrueOrderByNombreAsc();

  List<Concepto> findAllByOrderByNombreAsc();

  /** Nombre repetido sin distinguir mayúsculas, para el 409. */
  @Query("select c from Concepto c where lower(c.nombre) = lower(:nombre)")
  Optional<Concepto> buscarPorNombre(@Param("nombre") String nombre);
}
