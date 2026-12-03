package com.vetcat.expediente.repository;

import com.vetcat.expediente.entity.Consulta;
import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Consultas de la clínica activa; el esquema lo fija el {@code search_path}. */
public interface ConsultaRepository extends JpaRepository<Consulta, Long> {

  /** Candado exclusivo: serializa a quien guarda o cierra la misma consulta. */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("SELECT c FROM Consulta c WHERE c.id = :id")
  Optional<Consulta> bloquear(@Param("id") long id);

  Optional<Consulta> findByCitaId(Long citaId);
}
