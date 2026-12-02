package com.vetcat.catalogo.repository;

import com.vetcat.catalogo.entity.PagoPlan;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

/** Pagos manuales del plan, en el catálogo global. */
public interface PagoPlanRepository extends JpaRepository<PagoPlan, Long> {

  Optional<PagoPlan> findTopByClinicaIdOrderByPeriodoHastaDesc(Long clinicaId);
}
