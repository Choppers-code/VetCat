package com.vetcat.vacunas.repository;

import com.vetcat.vacunas.entity.VacunaAplicada;
import jakarta.persistence.LockModeType;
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
}
