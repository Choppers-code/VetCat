package com.vetcat.propietarios.service;

import com.vetcat.propietarios.entity.Propietario;
import com.vetcat.propietarios.repository.PropietarioRepository;
import java.util.Collection;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Puerta del módulo de propietarios para los demás módulos: nadie usa su repositorio. */
@Service
public class PropietarioFachada {

  private final PropietarioRepository propietarios;

  public PropietarioFachada(PropietarioRepository propietarios) {
    this.propietarios = propietarios;
  }

  /**
   * Exige un propietario activo de la clínica activa y lo retiene hasta el fin de la transacción de
   * quien llama, para que no se dé de baja mientras se le añade algo.
   *
   * @throws PropietarioNoEncontradoException si no existe en la clínica o está inactivo
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void retenerActivo(long propietarioId) {
    if (!retenerSiActivo(propietarioId)) {
      throw new PropietarioNoEncontradoException();
    }
  }

  /** Como {@link #retenerActivo}, para quien responde de otra forma ante un inactivo. */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public boolean retenerSiActivo(long propietarioId) {
    return propietarios.compartirActivo(propietarioId).isPresent();
  }

  /** Contacto de una ficha activa, retenida hasta el fin de la transacción de quien llama. */
  public record ContactoPropietario(String nombre, String correo) {}

  /**
   * Exige una ficha activa de la clínica activa y devuelve su contacto.
   *
   * @throws PropietarioNoEncontradoException si no existe en la clínica o está inactivo
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public ContactoPropietario retenerActivoConContacto(long propietarioId) {
    if (propietarios.compartirActivo(propietarioId).isEmpty()) {
      throw new PropietarioNoEncontradoException();
    }
    return propietarios
        .findById(propietarioId)
        .map(
            propietario ->
                new ContactoPropietario(propietario.getNombre(), propietario.getCorreo()))
        .orElseThrow(PropietarioNoEncontradoException::new);
  }

  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void retenerVinculado(long propietarioId, UUID clienteKeycloakId) {
    if (propietarios.compartirActivoDelCliente(propietarioId, clienteKeycloakId).isEmpty()) {
      throw new com.vetcat.mascotas.service.MascotaNoEncontradaException();
    }
  }

  /**
   * La mascota es de un propietario activo vinculado al cliente. No lanza excepción: quien llama
   * decide la respuesta sin marcar la transacción para deshacer.
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public boolean mascotaEsDelCliente(long mascotaId, UUID clienteKeycloakId) {
    return propietarios.mascotaEsDelCliente(mascotaId, clienteKeycloakId);
  }

  /** Cuenta de cliente vinculada al propietario de la mascota activa, si la hay. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Optional<UUID> clienteVinculadoDeMascota(long mascotaId) {
    return propietarios.clienteVinculadoDeMascota(mascotaId);
  }

  /** Cuenta del portal de cada propietario indicado, por id de propietario. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Map<Long, UUID> cuentasVinculadas(Collection<Long> propietarioIds) {
    if (propietarioIds.isEmpty()) {
      return Map.of();
    }
    return propietarios.cuentasVinculadas(propietarioIds).stream()
        .collect(
            Collectors.toMap(
                PropietarioRepository.CuentaVinculada::getPropietarioId,
                PropietarioRepository.CuentaVinculada::getCliente));
  }

  /**
   * De los propietarios indicados, los que tienen cuenta del portal vinculada. Una consulta para
   * toda la lista, sin llamar a Keycloak.
   */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Set<Long> conCuentaVinculada(Collection<Long> propietarioIds) {
    if (propietarioIds.isEmpty()) {
      return Set.of();
    }
    return Set.copyOf(propietarios.conCuentaVinculada(propietarioIds));
  }

  /** Nombres de los propietarios activos de la clínica por id; los inactivos no están. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public Map<Long, String> nombresActivos(Collection<Long> ids) {
    if (ids.isEmpty()) {
      return Map.of();
    }
    return propietarios.findAllById(ids).stream()
        .filter(Propietario::isActivo)
        .collect(Collectors.toMap(Propietario::getId, Propietario::getNombre));
  }

  /** Candado exclusivo del propietario, para dar de baja algo suyo. */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void bloquear(long propietarioId) {
    propietarios.bloquear(propietarioId).orElseThrow(PropietarioNoEncontradoException::new);
  }
}
