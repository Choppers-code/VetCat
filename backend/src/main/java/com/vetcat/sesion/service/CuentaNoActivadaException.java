package com.vetcat.sesion.service;

/**
 * La contraseña es correcta pero la cuenta tiene acciones pendientes en Keycloak (verificar el
 * correo o cambiar la contraseña). Responde 403 con un mensaje de activación, no 401 de
 * credenciales: Keycloak solo llega aquí con la contraseña correcta.
 */
public class CuentaNoActivadaException extends RuntimeException {

  public CuentaNoActivadaException() {
    super("La cuenta tiene acciones pendientes");
  }
}
