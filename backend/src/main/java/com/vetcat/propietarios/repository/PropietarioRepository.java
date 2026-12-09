package com.vetcat.propietarios.repository;

import com.vetcat.propietarios.entity.Propietario;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * Propietarios de la clínica activa.
 *
 * <p>El teléfono se normaliza en SQL con la misma expresión que la columna generada de {@code
 * tenant/V1}, para que Java y la base de datos no puedan discrepar.
 */
public interface PropietarioRepository extends JpaRepository<Propietario, Long> {

  /**
   * Serializa las altas de un mismo teléfono hasta el fin de la transacción. La clave incluye el
   * esquema porque los candados consultivos son de toda la base de datos.
   */
  @Query(
      value =
          """
          SELECT 1 FROM (SELECT pg_advisory_xact_lock(hashtextextended(
              current_schema() || ':' || regexp_replace(:telefono, '\\D', '', 'g'), 0))) AS candado
          """,
      nativeQuery = true)
  Integer bloquearTelefono(@Param("telefono") String telefono);

  @Query(
      value =
          """
          SELECT EXISTS (SELECT 1 FROM propietario
              WHERE telefono_normalizado = regexp_replace(:telefono, '\\D', '', 'g'))
          """,
      nativeQuery = true)
  boolean existeConTelefono(@Param("telefono") String telefono);

  /**
   * Indica si el teléfono es nuevo para ese propietario y ya lo tiene otro. Conservar el propio no
   * cuenta, aunque se comparta con otra ficha por un duplicado confirmado.
   */
  @Query(
      value =
          """
          SELECT EXISTS (SELECT 1 FROM propietario otro, propietario propio
              WHERE propio.id = :id AND otro.id <> propio.id
              AND otro.telefono_normalizado = regexp_replace(:telefono, '\\D', '', 'g')
              AND otro.telefono_normalizado <> propio.telefono_normalizado)
          """,
      nativeQuery = true)
  boolean cambiaAlTelefonoDeOtro(@Param("id") long id, @Param("telefono") String telefono);

  /**
   * Id del propietario si está activo, con un candado compartido hasta el fin de la transacción:
   * una baja en curso hace esperar y una posterior espera a esta transacción.
   */
  @Query(
      value = "SELECT id FROM propietario WHERE id = :id AND activo FOR SHARE",
      nativeQuery = true)
  Optional<Long> compartirActivo(@Param("id") long id);

  @Query(
      value =
          "SELECT p.id FROM propietario p "
              + "JOIN vinculacion_portal v ON v.propietario_id = p.id "
              + "WHERE p.id = :id AND p.activo "
              + "AND v.keycloak_id = CAST(:cliente AS uuid) "
              + "FOR SHARE",
      nativeQuery = true)
  Optional<Long> compartirActivoDelCliente(
      @Param("id") long id, @Param("cliente") java.util.UUID cliente);

  /** La mascota activa es de un propietario activo vinculado a la cuenta del cliente. */
  @Query(
      value =
          "SELECT EXISTS (SELECT 1 FROM mascota m "
              + "JOIN propietario p ON p.id = m.propietario_id "
              + "JOIN vinculacion_portal v ON v.propietario_id = p.id "
              + "WHERE m.id = :mascota AND m.activo AND p.activo "
              + "AND v.keycloak_id = CAST(:cliente AS uuid))",
      nativeQuery = true)
  boolean mascotaEsDelCliente(
      @Param("mascota") long mascota, @Param("cliente") java.util.UUID cliente);

  /** Ids de los propietarios indicados que tienen una cuenta del portal vinculada. */
  @Query(
      value = "SELECT propietario_id FROM vinculacion_portal WHERE propietario_id IN (:ids)",
      nativeQuery = true)
  List<Long> conCuentaVinculada(@Param("ids") Collection<Long> ids);

  /** Cuenta del portal de cada propietario indicado, en una sola consulta. */
  @Query(
      value =
          """
          SELECT propietario_id AS propietarioId, keycloak_id AS cliente
          FROM vinculacion_portal WHERE propietario_id IN (:ids)
          """,
      nativeQuery = true)
  List<CuentaVinculada> cuentasVinculadas(@Param("ids") Collection<Long> ids);

  /** Cuenta del portal de un propietario. */
  interface CuentaVinculada {

    Long getPropietarioId();

    java.util.UUID getCliente();
  }

  /** Cuenta de cliente vinculada al propietario de la mascota activa, si existe. */
  @Query(
      value =
          "SELECT v.keycloak_id FROM mascota m "
              + "JOIN propietario p ON p.id = m.propietario_id "
              + "JOIN vinculacion_portal v ON v.propietario_id = p.id "
              + "WHERE m.id = :mascota AND m.activo AND p.activo",
      nativeQuery = true)
  Optional<java.util.UUID> clienteVinculadoDeMascota(@Param("mascota") long mascota);

  /**
   * Id del propietario, activo o no, con un candado exclusivo hasta el fin de la transacción:
   * espera a quien lo retenga con {@link #compartirActivo} y le hace esperar.
   */
  @Query(value = "SELECT id FROM propietario WHERE id = :id FOR UPDATE", nativeQuery = true)
  Optional<Long> bloquear(@Param("id") long id);

  @Modifying(flushAutomatically = true, clearAutomatically = true)
  @Query(
      """
      UPDATE Propietario p SET p.activo = :activo, p.actualizadoEn = :ahora
      WHERE p.id = :id AND p.activo <> :activo
      """)
  void cambiarActivo(
      @Param("id") long id, @Param("activo") boolean activo, @Param("ahora") Instant ahora);
}
