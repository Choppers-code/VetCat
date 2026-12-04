package com.vetcat.propietarios.service;

import com.vetcat.propietarios.repository.PropietarioRepository;
import java.util.UUID;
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

  /** Candado exclusivo del propietario, para dar de baja algo suyo. */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void bloquear(long propietarioId) {
    propietarios.bloquear(propietarioId).orElseThrow(PropietarioNoEncontradoException::new);
  }
}
