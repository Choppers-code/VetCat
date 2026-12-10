package com.vetcat.sesion.service;

import com.vetcat.sesion.LimiteDeLogin;
import com.vetcat.sesion.dto.SesionRequest;
import com.vetcat.sesion.dto.SesionResponse;
import org.springframework.stereotype.Service;

/**
 * El caso de uso del login propio (ADR-0013): limitar intentos, canjear en Keycloak y devolver los
 * tokens. No toca la base de datos ni el tenant: la sesión de clínica sigue en {@code
 * com.vetcat.sesion.SesionService}.
 */
@Service
public class SesionBffService {

  private final KeycloakSesionClient keycloak;
  private final LimiteDeLogin limite;

  public SesionBffService(KeycloakSesionClient keycloak, LimiteDeLogin limite) {
    this.keycloak = keycloak;
    this.limite = limite;
  }

  /**
   * Inicia sesión con las credenciales de la persona.
   *
   * @param solicitud correo y contraseña
   * @param ip IP del cliente, solo para el límite de intentos
   */
  public SesionResponse iniciar(SesionRequest solicitud, String ip) {
    limite.exigir(ip);
    return keycloak.iniciar(solicitud.correo(), solicitud.contrasena());
  }

  public SesionResponse renovar(String refresco) {
    return keycloak.renovar(refresco);
  }

  public void cerrar(String refresco) {
    keycloak.cerrar(refresco);
  }
}
