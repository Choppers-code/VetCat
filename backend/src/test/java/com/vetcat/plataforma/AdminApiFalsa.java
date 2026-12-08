package com.vetcat.plataforma;

import com.jayway.jsonpath.JsonPath;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Doble contractual de la Admin API de Keycloak: solo los endpoints que usa el adaptador.
 *
 * <p>Guarda usuarios por correo, roles por usuario y las acciones que se pidieron por correo, para
 * que las pruebas comprueben el contrato sin levantar un Keycloak real. También sabe fallar (500) y
 * simular un 409 al crear, que es la carrera entre dos altas.
 */
final class AdminApiFalsa implements AutoCloseable {

  static final String TOKEN = "token-de-prueba";
  static final String USUARIO = "admin";
  static final String CLAVE = "clave-de-prueba";
  static final String SECRETO = "secreto-de-prueba";

  private static final String REALM = "vetcat";
  private static final String ROL = "clinica_admin";
  private static final String ROL_ID = "rol-clinica-admin";

  private final HttpServer servidor;
  private final Map<String, String> usuarios = new ConcurrentHashMap<>();
  private final Map<String, List<String>> roles = new ConcurrentHashMap<>();
  private final List<String> acciones = new CopyOnWriteArrayList<>();
  private final List<String> destinatarios = new CopyOnWriteArrayList<>();
  private final AtomicBoolean falla = new AtomicBoolean();
  private final AtomicBoolean conflictoAlCrear = new AtomicBoolean();
  private final AtomicBoolean cerrada = new AtomicBoolean();
  private final AtomicInteger creaciones = new AtomicInteger();
  private final AtomicInteger asignaciones = new AtomicInteger();

  AdminApiFalsa() {
    try {
      servidor = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
    } catch (IOException excepcion) {
      throw new IllegalStateException("No se pudo levantar la Admin API falsa", excepcion);
    }
    servidor.createContext("/", this::atiende);
    servidor.start();
  }

  /** Mismo id determinista que devuelve la API falsa para ese correo. */
  static UUID idDe(String correo) {
    return UUID.nameUUIDFromBytes(correo.getBytes(StandardCharsets.UTF_8));
  }

  String url() {
    return "http://127.0.0.1:" + servidor.getAddress().getPort();
  }

  void reinicia() {
    usuarios.clear();
    roles.clear();
    acciones.clear();
    destinatarios.clear();
    falla.set(false);
    conflictoAlCrear.set(false);
    creaciones.set(0);
    asignaciones.set(0);
  }

  void falla() {
    falla.set(true);
  }

  void conflictoAlCrear() {
    conflictoAlCrear.set(true);
  }

  void siembra(String correo) {
    usuarios.put(correo, idDe(correo).toString());
  }

  int creaciones() {
    return creaciones.get();
  }

  int asignaciones() {
    return asignaciones.get();
  }

  List<String> acciones() {
    return acciones;
  }

  List<String> destinatarios() {
    return destinatarios;
  }

  List<String> rolesDe(String usuarioId) {
    return roles.getOrDefault(usuarioId, List.of());
  }

  Map<String, String> usuarios() {
    return usuarios;
  }

  @Override
  public void close() {
    if (cerrada.compareAndSet(false, true)) {
      servidor.stop(0);
    }
  }

  private void atiende(HttpExchange intercambio) throws IOException {
    try {
      if (falla.get()) {
        responde(intercambio, 500, "{\"error\":\"no disponible\"}");
        return;
      }
      String metodo = intercambio.getRequestMethod();
      String ruta = intercambio.getRequestURI().getPath();
      if (ruta.endsWith("/protocol/openid-connect/token")) {
        token(intercambio);
        return;
      }
      if (!ruta.startsWith("/admin/realms/" + REALM)) {
        responde(intercambio, 404, "");
        return;
      }
      if (!("Bearer " + TOKEN).equals(intercambio.getRequestHeaders().getFirst("Authorization"))) {
        responde(intercambio, 401, "");
        return;
      }
      String usuariosRuta = "/admin/realms/" + REALM + "/users";
      if (usuariosRuta.equals(ruta) && "GET".equals(metodo)) {
        buscaUsuarios(intercambio);
        return;
      }
      if (usuariosRuta.equals(ruta) && "POST".equals(metodo)) {
        creaUsuario(intercambio);
        return;
      }
      if (("/admin/realms/" + REALM + "/roles/" + ROL).equals(ruta) && "GET".equals(metodo)) {
        responde(intercambio, 200, "{\"id\":\"" + ROL_ID + "\",\"name\":\"" + ROL + "\"}");
        return;
      }
      Matcher mapeo =
          Pattern.compile("^/admin/realms/" + REALM + "/users/([^/]+)/role-mappings/realm$")
              .matcher(ruta);
      if (mapeo.matches() && "GET".equals(metodo)) {
        rolesDelUsuario(intercambio, mapeo.group(1));
        return;
      }
      if (mapeo.matches() && "POST".equals(metodo)) {
        asignaRol(intercambio, mapeo.group(1));
        return;
      }
      Matcher correo =
          Pattern.compile("^/admin/realms/" + REALM + "/users/([^/]+)/execute-actions-email$")
              .matcher(ruta);
      if (correo.matches() && "PUT".equals(metodo)) {
        enviaCorreo(intercambio, correo.group(1));
        return;
      }
      responde(intercambio, 404, "");
    } finally {
      intercambio.close();
    }
  }

  private void token(HttpExchange intercambio) throws IOException {
    Map<String, String> parametros = formulario(lee(intercambio));
    String tipo = parametros.getOrDefault("grant_type", "");
    boolean valido =
        ("password".equals(tipo)
                && USUARIO.equals(parametros.get("username"))
                && CLAVE.equals(parametros.get("password")))
            || ("client_credentials".equals(tipo)
                && SECRETO.equals(parametros.get("client_secret")));
    if (parametros.get("client_id") == null || !valido) {
      responde(intercambio, 401, "{\"error\":\"invalid_grant\"}");
      return;
    }
    responde(intercambio, 200, "{\"access_token\":\"" + TOKEN + "\",\"expires_in\":300}");
  }

  private void buscaUsuarios(HttpExchange intercambio) throws IOException {
    Map<String, String> consulta = consulta(intercambio.getRequestURI().getRawQuery());
    String correo = consulta.get("email");
    StringBuilder cuerpo = new StringBuilder("[");
    for (Map.Entry<String, String> usuario : usuarios.entrySet()) {
      if (correo != null && !correo.equals(usuario.getKey())) {
        continue;
      }
      if (cuerpo.length() > 1) {
        cuerpo.append(',');
      }
      cuerpo
          .append("{\"id\":\"")
          .append(usuario.getValue())
          .append("\",\"email\":\"")
          .append(usuario.getKey())
          .append("\",\"username\":\"")
          .append(usuario.getKey())
          .append("\",\"enabled\":true}");
    }
    responde(intercambio, 200, cuerpo.append(']').toString());
  }

  private void creaUsuario(HttpExchange intercambio) throws IOException {
    String correo = JsonPath.read(lee(intercambio), "$.email");
    if (conflictoAlCrear.getAndSet(false) || usuarios.containsKey(correo)) {
      siembra(correo);
      responde(intercambio, 409, "{\"errorMessage\":\"User exists with same email\"}");
      return;
    }
    String id = idDe(correo).toString();
    usuarios.put(correo, id);
    creaciones.incrementAndGet();
    intercambio.getResponseHeaders().add("Location", "/admin/realms/" + REALM + "/users/" + id);
    responde(intercambio, 201, "");
  }

  private void rolesDelUsuario(HttpExchange intercambio, String usuarioId) throws IOException {
    StringBuilder cuerpo = new StringBuilder("[");
    for (String rol : roles.getOrDefault(usuarioId, List.of())) {
      if (cuerpo.length() > 1) {
        cuerpo.append(',');
      }
      cuerpo.append("{\"id\":\"").append(ROL_ID).append("\",\"name\":\"").append(rol).append("\"}");
    }
    responde(intercambio, 200, cuerpo.append(']').toString());
  }

  private void asignaRol(HttpExchange intercambio, String usuarioId) throws IOException {
    List<String> nombres = JsonPath.read(lee(intercambio), "$[*].name");
    List<String> actuales = new ArrayList<>(roles.getOrDefault(usuarioId, List.of()));
    for (String nombre : nombres) {
      if (!actuales.contains(nombre)) {
        actuales.add(nombre);
        asignaciones.incrementAndGet();
      }
    }
    roles.put(usuarioId, actuales);
    responde(intercambio, 204, "");
  }

  private void enviaCorreo(HttpExchange intercambio, String usuarioId) throws IOException {
    acciones.addAll(JsonPath.read(lee(intercambio), "$[*]"));
    destinatarios.add(
        usuarios.entrySet().stream()
            .filter(usuario -> usuario.getValue().equals(usuarioId))
            .map(Map.Entry::getKey)
            .findFirst()
            .orElse(""));
    responde(intercambio, 204, "");
  }

  private static String lee(HttpExchange intercambio) throws IOException {
    return new String(intercambio.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
  }

  private static Map<String, String> formulario(String cuerpo) {
    Map<String, String> valores = new LinkedHashMap<>();
    for (String par : cuerpo.split("&")) {
      int igual = par.indexOf('=');
      if (igual > 0) {
        valores.put(
            URLDecoder.decode(par.substring(0, igual), StandardCharsets.UTF_8),
            URLDecoder.decode(par.substring(igual + 1), StandardCharsets.UTF_8));
      }
    }
    return valores;
  }

  private static Map<String, String> consulta(String consulta) {
    return formulario(consulta == null ? "" : consulta);
  }

  private static void responde(HttpExchange intercambio, int estado, String cuerpo)
      throws IOException {
    byte[] bytes = cuerpo.getBytes(StandardCharsets.UTF_8);
    intercambio.getResponseHeaders().add("Content-Type", "application/json");
    if (bytes.length == 0) {
      intercambio.sendResponseHeaders(estado, -1);
      return;
    }
    intercambio.sendResponseHeaders(estado, bytes.length);
    try (OutputStream salida = intercambio.getResponseBody()) {
      salida.write(bytes);
    }
  }
}
