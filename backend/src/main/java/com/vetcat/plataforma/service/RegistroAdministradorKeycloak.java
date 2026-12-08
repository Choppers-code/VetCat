package com.vetcat.plataforma.service;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.vetcat.plataforma.KeycloakAdminProperties;
import java.net.URI;
import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import java.util.function.Supplier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/**
 * Registra al administrador de una clínica contra la Admin API de Keycloak (CLI-002).
 *
 * <p>Es idempotente por correo: si el usuario ya existe se reutiliza, se le asegura el rol
 * clinica_admin y se le reenvía el correo. Las acciones del correo son VERIFY_EMAIL (la cuenta la
 * crea un administrador) y UPDATE_PASSWORD (para fijar su contraseña); Keycloak omite la primera si
 * el correo ya está verificado.
 *
 * <p>Si Keycloak no responde o rechaza algo, se lanza {@link AdministradorNoDisponibleException}
 * con la causa adjunta y el alta de la clínica se deshace. El log dice qué paso falló (token,
 * búsqueda, alta, rol o correo) y el status, para distinguir un 403 de permisos de un fallo de
 * SMTP; el cliente solo recibe el mensaje genérico del 503. Un usuario creado antes del fallo queda
 * en Keycloak: la siguiente alta con el mismo correo lo reutiliza en vez de duplicarlo.
 */
@Component
public class RegistroAdministradorKeycloak implements RegistroAdministrador {

  private static final Logger LOG = LoggerFactory.getLogger(RegistroAdministradorKeycloak.class);
  private static final String ROL = "clinica_admin";
  private static final String ACCION_VERIFICAR = "VERIFY_EMAIL";
  private static final String ACCION_CONTRASENA = "UPDATE_PASSWORD";

  private final KeycloakAdminProperties propiedades;
  private final RestClient http;

  public RegistroAdministradorKeycloak(KeycloakAdminProperties propiedades) {
    this.propiedades = propiedades;
    this.http =
        RestClient.builder()
            .baseUrl(propiedades.url())
            .requestFactory(fabricaConTiemposLimite())
            .build();
  }

  /** Paso de la Admin API que falló; solo va al log, nunca a la respuesta. */
  private enum Paso {
    TOKEN,
    BUSQUEDA,
    ALTA,
    ROL,
    CORREO
  }

  /** Sin tiempos límite, un Keycloak colgado dejaría el alta esperando para siempre. */
  private static JdkClientHttpRequestFactory fabricaConTiemposLimite() {
    HttpClient cliente = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
    JdkClientHttpRequestFactory fabrica = new JdkClientHttpRequestFactory(cliente);
    fabrica.setReadTimeout(Duration.ofSeconds(5));
    return fabrica;
  }

  @Override
  public UUID registrar(Long clinicaId, String nombre, String correo) {
    if (correo == null || correo.isBlank()) {
      throw new AdministradorNoDisponibleException();
    }
    try {
      String token = token();
      Usuario usuario = usuarioPorCorreo(token, correo);
      if (usuario == null) {
        usuario = crearOReutilizar(token, nombre, correo);
      }
      asegurarRol(token, usuario.id());
      enviarCorreo(token, usuario.id());
      LOG.info("Administrador registrado en Keycloak para la clínica {}", clinicaId);
      return UUID.fromString(usuario.id());
    } catch (AdministradorNoDisponibleException excepcion) {
      throw excepcion;
    } catch (RuntimeException excepcion) {
      LOG.warn(
          "No se pudo registrar al administrador en Keycloak: {}",
          excepcion.getClass().getSimpleName());
      throw new AdministradorNoDisponibleException(excepcion);
    }
  }

  /**
   * Pide el token con el que se llama a la Admin API.
   *
   * <p>Con secreto, la cuenta de servicio del cliente en el realm de la aplicación; sin él, el
   * usuario administrador del realm maestro, que es el único que existe por defecto.
   */
  private String token() {
    return enElPaso(
        Paso.TOKEN,
        () -> {
          boolean conSecreto = tieneTexto(propiedades.admin().secreto());
          MultiValueMap<String, String> formulario = new LinkedMultiValueMap<>();
          formulario.add("grant_type", conSecreto ? "client_credentials" : "password");
          formulario.add("client_id", propiedades.admin().cliente());
          if (conSecreto) {
            formulario.add("client_secret", propiedades.admin().secreto());
          } else {
            formulario.add("username", textoO(propiedades.admin().usuario(), ""));
            formulario.add("password", textoO(propiedades.admin().clave(), ""));
          }
          String realm = conSecreto ? propiedades.realm() : "master";
          RespuestaToken respuesta =
              http.post()
                  .uri("/realms/{realm}/protocol/openid-connect/token", realm)
                  .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                  .body(formulario)
                  .retrieve()
                  .body(RespuestaToken.class);
          if (respuesta == null || !tieneTexto(respuesta.accessToken())) {
            throw fallo(Paso.TOKEN, "respuesta sin access_token");
          }
          return respuesta.accessToken();
        });
  }

  /**
   * Busca al usuario por correo exacto. Si Keycloak devolviera más de uno, falla cerrada: tomar el
   * primero podría mandar el correo o el rol a la persona equivocada.
   */
  private Usuario usuarioPorCorreo(String token, String correo) {
    return enElPaso(
        Paso.BUSQUEDA,
        () -> {
          Usuario[] usuarios =
              http.get()
                  .uri(ruta("/users?email={correo}&exact=true"), correo)
                  .headers(cabeceras -> cabeceras.setBearerAuth(token))
                  .retrieve()
                  .body(Usuario[].class);
          if (usuarios == null || usuarios.length == 0) {
            return null;
          }
          if (usuarios.length > 1) {
            throw fallo(Paso.BUSQUEDA, "más de un usuario con el mismo correo");
          }
          return usuarios[0];
        });
  }

  /**
   * Crea el usuario. Un 409 significa que otra petición lo creó entre la búsqueda y el alta: se
   * relee por correo en vez de fallar, porque el resultado buscado es el mismo.
   */
  private Usuario crearOReutilizar(String token, String nombre, String correo) {
    Usuario creado =
        enElPaso(
            Paso.ALTA,
            () ->
                http.post()
                    .uri(ruta("/users"))
                    .headers(cabeceras -> cabeceras.setBearerAuth(token))
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(new NuevoUsuario(correo, correo, nombre, true, false))
                    .exchange(
                        (peticion, respuesta) -> {
                          int estado = respuesta.getStatusCode().value();
                          if (estado == 201) {
                            return new Usuario(
                                idDe(respuesta.getHeaders().getLocation()), correo, correo);
                          }
                          if (estado == 409) {
                            return null;
                          }
                          throw fallo(Paso.ALTA, estado);
                        }));
    if (creado != null) {
      return creado;
    }
    Usuario existente = usuarioPorCorreo(token, correo);
    if (existente == null) {
      throw fallo(Paso.ALTA, "409 sin usuario que reutilizar");
    }
    return existente;
  }

  private void asegurarRol(String token, String usuarioId) {
    enElPaso(
        Paso.ROL,
        () -> {
          Rol rol =
              http.get()
                  .uri(ruta("/roles/{rol}"), ROL)
                  .headers(cabeceras -> cabeceras.setBearerAuth(token))
                  .retrieve()
                  .body(Rol.class);
          if (rol == null) {
            throw fallo(Paso.ROL, "rol sin representación");
          }
          Rol[] actuales =
              http.get()
                  .uri(ruta("/users/{id}/role-mappings/realm"), usuarioId)
                  .headers(cabeceras -> cabeceras.setBearerAuth(token))
                  .retrieve()
                  .body(Rol[].class);
          boolean yaLoTiene =
              actuales != null
                  && Arrays.stream(actuales).anyMatch(asignado -> ROL.equals(asignado.name()));
          if (yaLoTiene) {
            return;
          }
          int estado =
              http.post()
                  .uri(ruta("/users/{id}/role-mappings/realm"), usuarioId)
                  .headers(cabeceras -> cabeceras.setBearerAuth(token))
                  .contentType(MediaType.APPLICATION_JSON)
                  .body(List.of(rol))
                  .exchange((peticion, respuesta) -> respuesta.getStatusCode().value());
          if (estado != 204 && estado != 200 && estado != 409) {
            throw fallo(Paso.ROL, estado);
          }
        });
  }

  private void enviarCorreo(String token, String usuarioId) {
    enElPaso(
        Paso.CORREO,
        () -> {
          int estado =
              http.put()
                  .uri(ruta("/users/{id}/execute-actions-email"), usuarioId)
                  .headers(cabeceras -> cabeceras.setBearerAuth(token))
                  .contentType(MediaType.APPLICATION_JSON)
                  .body(List.of(ACCION_VERIFICAR, ACCION_CONTRASENA))
                  .exchange((peticion, respuesta) -> respuesta.getStatusCode().value());
          if (estado < 200 || estado >= 300) {
            throw fallo(Paso.CORREO, estado);
          }
        });
  }

  private String ruta(String sufijo) {
    return "/admin/realms/" + propiedades.realm() + sufijo;
  }

  /** Ejecuta un paso y traduce cualquier fallo a la excepción de 503 con su causa. */
  private <T> T enElPaso(Paso paso, Supplier<T> llamada) {
    try {
      return llamada.get();
    } catch (AdministradorNoDisponibleException excepcion) {
      throw excepcion;
    } catch (RuntimeException excepcion) {
      throw fallo(paso, excepcion);
    }
  }

  private void enElPaso(Paso paso, Runnable llamada) {
    enElPaso(
        paso,
        () -> {
          llamada.run();
          return null;
        });
  }

  private static AdministradorNoDisponibleException fallo(Paso paso, int estado) {
    LOG.warn("La Admin API de Keycloak falló en {}: status {}", paso, estado);
    return new AdministradorNoDisponibleException(
        new IllegalStateException(paso + " respondió " + estado));
  }

  private static AdministradorNoDisponibleException fallo(Paso paso, String motivo) {
    LOG.warn("La Admin API de Keycloak falló en {}: {}", paso, motivo);
    return new AdministradorNoDisponibleException(new IllegalStateException(motivo));
  }

  private static AdministradorNoDisponibleException fallo(Paso paso, RuntimeException causa) {
    if (causa instanceof RestClientResponseException respuesta) {
      LOG.warn(
          "La Admin API de Keycloak falló en {}: status {}",
          paso,
          respuesta.getStatusCode().value());
    } else {
      LOG.warn("La Admin API de Keycloak falló en {}: {}", paso, causa.getClass().getSimpleName());
    }
    return new AdministradorNoDisponibleException(causa);
  }

  private static String idDe(URI ubicacion) {
    if (ubicacion == null) {
      throw fallo(Paso.ALTA, "alta sin Location");
    }
    String ruta = ubicacion.getPath();
    return ruta.substring(ruta.lastIndexOf('/') + 1);
  }

  private static boolean tieneTexto(String valor) {
    return valor != null && !valor.isBlank();
  }

  private static String textoO(String valor, String porDefecto) {
    return valor == null ? porDefecto : valor;
  }

  @JsonIgnoreProperties(ignoreUnknown = true)
  private record RespuestaToken(@JsonProperty("access_token") String accessToken) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  private record Usuario(String id, String email, String username) {}

  @JsonIgnoreProperties(ignoreUnknown = true)
  private record Rol(String id, String name) {}

  private record NuevoUsuario(
      String username, String email, String firstName, boolean enabled, boolean emailVerified) {}
}
