package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.TurnoCaja;
import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

/** Turnos de caja de la clínica (FAC-009 y FAC-010). */
public interface TurnoCajaRepository extends JpaRepository<TurnoCaja, Long> {

  Optional<TurnoCaja> findFirstByCerradoEnIsNull();

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("select t from TurnoCaja t where t.cerradoEn is null")
  Optional<TurnoCaja> bloquearAbierto();
}
