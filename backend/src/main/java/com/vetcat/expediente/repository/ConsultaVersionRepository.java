package com.vetcat.expediente.repository;

import com.vetcat.expediente.entity.ConsultaVersion;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Versiones de las consultas de la clínica activa. */
public interface ConsultaVersionRepository extends JpaRepository<ConsultaVersion, Long> {

  @Query("SELECT COALESCE(MAX(v.numero), 0) FROM ConsultaVersion v WHERE v.consultaId = :id")
  int ultimoNumero(@Param("id") long consultaId);

  Optional<ConsultaVersion> findFirstByConsultaIdOrderByNumeroDesc(Long consultaId);

  Optional<ConsultaVersion> findByConsultaIdAndNumero(Long consultaId, int numero);

  List<ConsultaVersion> findByConsultaIdOrderByNumeroDesc(Long consultaId);
}
