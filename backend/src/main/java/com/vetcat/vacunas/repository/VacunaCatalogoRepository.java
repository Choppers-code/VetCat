package com.vetcat.vacunas.repository;

import com.vetcat.vacunas.entity.VacunaCatalogo;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

/** Consultas del catálogo dentro del tenant activo. */
public interface VacunaCatalogoRepository extends JpaRepository<VacunaCatalogo, Long> {

  List<VacunaCatalogo> findByActivoTrueOrderByEspecieAscNombreAscIdAsc();
}
