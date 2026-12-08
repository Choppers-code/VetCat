package com.vetcat.plataforma.service;

import java.util.Set;
import java.util.UUID;

/**
 * Registra al personal de una clínica en Keycloak (CON-002).
 *
 * <p>Es idempotente por correo: si la cuenta ya existe se reutiliza, sin duplicarla, y se le
 * aseguran los roles pedidos. Nunca quita roles, porque la misma cuenta puede tener otro rol en
 * otra clínica; los roles efectivos los decide {@code catalogo.usuario_clinica} (ADR-0003).
 */
public interface RegistroDePersonal {

  /**
   * Asegura la cuenta de Keycloak de la persona, sus roles de clínica y el correo para fijar su
   * contraseña.
   *
   * @return el identificador de Keycloak de la cuenta, nueva o existente
   * @throws AdministradorNoDisponibleException si Keycloak no responde o rechaza el registro
   */
  UUID registrar(Long clinicaId, String nombre, String correo, Set<String> roles);
}
