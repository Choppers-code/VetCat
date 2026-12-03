package com.vetcat.portal.repository;

import com.vetcat.portal.entity.VinculacionPortal;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Vinculaciones de la clínica activa; el esquema lo fija el {@code search_path}. */
public interface VinculacionPortalRepository extends JpaRepository<VinculacionPortal, Long> {

  /**
   * Vincula la cuenta si el propietario está libre. La unicidad la decide la base de datos: dos
   * canjes simultáneos no pueden vincular dos cuentas.
   *
   * @return 1 si vinculó, 0 si el propietario ya tenía cuenta
   */
  @Modifying
  @Query(
      value =
          "INSERT INTO vinculacion_portal (propietario_id, keycloak_id)"
              + " VALUES (:propietario, :cuenta) ON CONFLICT (propietario_id) DO NOTHING",
      nativeQuery = true)
  int vincularSiLibre(@Param("propietario") long propietario, @Param("cuenta") UUID cuenta);

  @Query(
      value =
          "SELECT EXISTS (SELECT 1 FROM vinculacion_portal"
              + " WHERE propietario_id = :propietario AND keycloak_id = :cuenta)",
      nativeQuery = true)
  boolean estaVinculadoA(@Param("propietario") long propietario, @Param("cuenta") UUID cuenta);

  @Query(
      value =
          "SELECT EXISTS (SELECT 1 FROM vinculacion_portal WHERE propietario_id = :propietario)",
      nativeQuery = true)
  boolean tieneCuenta(@Param("propietario") long propietario);

  /**
   * Propietarios activos vinculados a la cuenta. Un propietario dado de baja conserva su
   * vinculación pero no aparece hasta que se reactive.
   */
  @Query(
      value =
          """
          SELECT v.propietario_id FROM vinculacion_portal v
          JOIN propietario p ON p.id = v.propietario_id
          WHERE v.keycloak_id = :cuenta AND p.activo
          ORDER BY v.propietario_id
          """,
      nativeQuery = true)
  List<Long> propietariosActivosDe(@Param("cuenta") UUID cuenta);
}
