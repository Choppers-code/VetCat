package com.vetcat.sesion;

import static java.nio.charset.StandardCharsets.UTF_8;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Keycloak de mentira para las pruebas del BFF: responde a /token y /logout como el de verdad, sin
 * red externa ni contenedor.
 *
 * <p>El usuario bueno es demo@vetcat.dev con Demo-solo-local-2026; caido@vetcat.dev simula un
 * Keycloak roto (500). Guarda cada formulario recibido para comprobar qué mandó la API.
 */
final class KeycloakFalso {

  static final String USUARIO = "demo@vetcat.dev";
  static final String CLAVE = "Demo-solo-local-2026";
  static final String SECRETO = "secreto-de-prueba";

  private final HttpServer servidor;
  private final AtomicInteger contador = new AtomicInteger();
  private final List<Map<String, String>> peticiones = new ArrayList<>();

  private KeycloakFalso(HttpServer servidor) {
    this.servidor = servidor;
  }

  static KeycloakFalso iniciar() throws IOException {
    HttpServer servidor = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
    KeycloakFalso falso = new KeycloakFalso(servidor);
    servidor.createContext("/realms/vetcat/protocol/openid-connect/token", falso::token);
    servidor.createContext("/realms/vetcat/protocol/openid-connect/logout", falso::cerrar);
    servidor.start();
    return falso;
  }

  String url() {
    return "http://127.0.0.1:" + servidor.getAddress().getPort();
  }

  void detener() {
    servidor.stop(0);
  }

  /** Formulario de la última petición a la ruta indicada, o vacío si no hubo. */
  synchronized Map<String, String> ultima(String sufijo) {
    for (int i = peticiones.size() - 1; i >= 0; i--) {
      Map<String, String> peticion = peticiones.get(i);
      if (peticion.get("_ruta").endsWith(sufijo)) {
        return peticion;
      }
    }
    return Map.of();
  }

  private void token(HttpExchange intercambio) throws IOException {
    Map<String, String> formulario = leer(intercambio, "/token");
    if (!"vetcat-bff".equals(formulario.get("client_id"))
        || !SECRETO.equals(formulario.get("client_secret"))) {
      responder(intercambio, 401, "{\"error\":\"invalid_client\"}");
      return;
    }
    if ("password".equals(formulario.get("grant_type"))) {
      String usuario = formulario.get("username");
      String clave = formulario.get("password");
      if (USUARIO.equals(usuario) && CLAVE.equals(clave)) {
        int n = contador.incrementAndGet();
        responder(intercambio, 200, tokens(n, "refresco-bueno-" + n));
      } else if ("caido@vetcat.dev".equals(usuario)) {
        responder(intercambio, 500, "{\"error\":\"server_error\"}");
      } else if ("pendiente@vetcat.dev".equals(usuario) && CLAVE.equals(clave)) {
        // Contraseña correcta con VERIFY_EMAIL/UPDATE_PASSWORD pendientes.
        responder(
            intercambio,
            401,
            "{\"error\":\"invalid_grant\",\"error_description\":\"Account is not fully set up\"}");
      } else {
        responder(intercambio, 401, "{\"error\":\"invalid_grant\"}");
      }
      return;
    }
    if ("refresh_token".equals(formulario.get("grant_type"))) {
      String refresco = formulario.get("refresh_token");
      if (refresco != null && refresco.startsWith("refresco-bueno")) {
        responder(intercambio, 200, tokens(contador.incrementAndGet(), "refresco-bueno-nuevo"));
      } else {
        responder(intercambio, 400, "{\"error\":\"invalid_grant\"}");
      }
      return;
    }
    responder(intercambio, 400, "{\"error\":\"unsupported_grant_type\"}");
  }

  private void cerrar(HttpExchange intercambio) throws IOException {
    Map<String, String> formulario = leer(intercambio, "/logout");
    String refresco = formulario.get("refresh_token");
    if (refresco != null && refresco.startsWith("refresco-bueno")) {
      intercambio.sendResponseHeaders(204, -1);
      intercambio.close();
    } else {
      // Como Keycloak: un refresco vencido o ya revocado responde 400.
      responder(intercambio, 400, "{\"error\":\"invalid_grant\"}");
    }
  }

  private Map<String, String> leer(HttpExchange intercambio, String ruta) throws IOException {
    String cuerpo = new String(intercambio.getRequestBody().readAllBytes(), UTF_8);
    Map<String, String> formulario = new LinkedHashMap<>();
    formulario.put("_ruta", ruta);
    for (String par : cuerpo.split("&")) {
      if (par.isBlank()) {
        continue;
      }
      String[] partes = par.split("=", 2);
      formulario.put(
          URLDecoder.decode(partes[0], UTF_8),
          partes.length > 1 ? URLDecoder.decode(partes[1], UTF_8) : "");
    }
    synchronized (this) {
      peticiones.add(formulario);
    }
    return formulario;
  }

  private static String tokens(int n, String refresco) {
    return "{\"access_token\":\"acceso-"
        + n
        + "\",\"refresh_token\":\""
        + refresco
        + "\",\"id_token\":\"id-"
        + n
        + "\",\"expires_in\":300,\"refresh_expires_in\":1800,\"token_type\":\"Bearer\"}";
  }

  private static void responder(HttpExchange intercambio, int estado, String cuerpo)
      throws IOException {
    byte[] bytes = cuerpo.getBytes(UTF_8);
    intercambio.getResponseHeaders().add("Content-Type", "application/json");
    intercambio.sendResponseHeaders(estado, bytes.length);
    try (OutputStream salida = intercambio.getResponseBody()) {
      salida.write(bytes);
    }
  }
}
