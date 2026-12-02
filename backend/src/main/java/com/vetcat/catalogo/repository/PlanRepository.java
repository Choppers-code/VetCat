package com.vetcat.catalogo.repository;

import com.vetcat.catalogo.entity.Plan;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

/** Catálogo global de planes. */
public interface PlanRepository extends JpaRepository<Plan, Long> {

  Optional<Plan> findByNombreIgnoreCase(String nombre);
}
