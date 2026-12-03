package com.vetcat.expediente.repository;

import com.vetcat.expediente.entity.Consulta;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/** Auditoría de la clínica activa: quién leyó o cambió qué (RNF-AUD-002). Solo se inserta. */
public interface AuditoriaRepository extends Repository<Consulta, Long> {

  @Modifying
  @Query(
      value =
          "INSERT INTO auditoria (actor_keycloak_id, accion, entidad, entidad_id)"
              + " VALUES (:actor, :accion, :entidad, :entidadId)",
      nativeQuery = true)
  void registrar(
      @Param("actor") UUID actor,
      @Param("accion") String accion,
      @Param("entidad") String entidad,
      @Param("entidadId") long entidadId);
}
