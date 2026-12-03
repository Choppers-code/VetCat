package com.vetcat.catalogo.repository;

import com.vetcat.catalogo.entity.CodigoVinculacion;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Códigos de vinculación del portal, siempre leídos del catálogo global. */
public interface CodigoVinculacionRepository extends JpaRepository<CodigoVinculacion, Long> {

  /** Código vigente: sin usar y sin caducar. */
  @Query(
      "select c from CodigoVinculacion c where c.codigoHash = :hash"
          + " and c.usadoEn is null and c.expiraEn > :ahora")
  Optional<CodigoVinculacion> vigentePorResumen(
      @Param("hash") String hash, @Param("ahora") Instant ahora);

  /**
   * Marca el código como usado solo si nadie lo usó antes. La condición está en la sentencia: dos
   * canjes simultáneos no pueden marcarlo los dos.
   *
   * @return 1 si lo marcó, 0 si ya estaba usado
   */
  @Modifying
  @Query(
      value =
          "UPDATE catalogo.codigo_vinculacion SET usado_en = :ahora, usado_por = :cuenta"
              + " WHERE id = :id AND usado_en IS NULL",
      nativeQuery = true)
  int marcarUsado(
      @Param("id") long id, @Param("cuenta") UUID cuenta, @Param("ahora") Instant ahora);

  /** Caduca los códigos pendientes de una ficha: el nuevo reemplaza a los anteriores. */
  @Modifying
  @Query(
      value =
          "UPDATE catalogo.codigo_vinculacion SET expira_en = GREATEST(creado_en, :ahora)"
              + " WHERE clinica_id = :clinica AND propietario_id = :propietario"
              + " AND usado_en IS NULL AND expira_en > :ahora",
      nativeQuery = true)
  int caducarPendientes(
      @Param("clinica") long clinica,
      @Param("propietario") long propietario,
      @Param("ahora") Instant ahora);
}
