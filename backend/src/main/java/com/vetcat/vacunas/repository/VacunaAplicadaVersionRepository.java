package com.vetcat.vacunas.repository;

import com.vetcat.vacunas.entity.VacunaAplicadaVersion;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Versiones de las aplicaciones de la clínica activa. */
public interface VacunaAplicadaVersionRepository
    extends JpaRepository<VacunaAplicadaVersion, Long> {

  @Query(
      "SELECT COALESCE(MAX(v.numero), 0) FROM VacunaAplicadaVersion v"
          + " WHERE v.vacunaAplicadaId = :id")
  int ultimoNumero(@Param("id") long id);
}
