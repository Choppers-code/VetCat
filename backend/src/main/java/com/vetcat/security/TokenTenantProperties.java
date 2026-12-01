package com.vetcat.security;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuración del token de tenant que emite la API (ADR-0003).
 *
 * <p>La clave actual llega por entorno (`VETCAT_TOKEN_CLAVE`) y no tiene valor por defecto: sin
 * ella la API no arranca, igual que sin la contraseña de la base. Para rotar sin cortar sesiones se
 * pueden declarar varias claves en `vetcat.token.claves` (`kid -> clave`): la actual es la que
 * corresponde a `kid` y el decodificador acepta también las anteriores mientras se retiran.
 *
 * @param emisor valor de `iss` del token; el decodificador solo acepta este
 * @param vigencia vida del token, 15 minutos por defecto
 * @param clave clave HMAC de al menos 32 bytes; se usa cuando no hay `claves`
 * @param kid identificador de la clave actual
 * @param claves claves por `kid`; si está vacío se usa solo `clave`/`kid`
 */
@ConfigurationProperties("vetcat.token")
public record TokenTenantProperties(
    String emisor, Duration vigencia, String clave, String kid, Map<String, String> claves) {

  public TokenTenantProperties {
    emisor = emisor == null || emisor.isBlank() ? "vetcat-api" : emisor;
    vigencia =
        vigencia == null || vigencia.isNegative() || vigencia.isZero()
            ? Duration.ofMinutes(15)
            : vigencia;
    kid = kid == null || kid.isBlank() ? "dev-1" : kid;
    claves = claves == null ? Map.of() : Map.copyOf(claves);
    claves.forEach(
        (claveKid, valor) -> {
          if (claveKid == null || claveKid.isBlank()) {
            throw new IllegalArgumentException("vetcat.token.claves tiene una entrada sin kid");
          }
          if (valor == null || valor.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new IllegalArgumentException(
                "La clave " + claveKid + " de vetcat.token.claves mide menos de 32 bytes");
          }
        });
    if (claves.isEmpty()) {
      if (clave == null || clave.getBytes(StandardCharsets.UTF_8).length < 32) {
        throw new IllegalArgumentException(
            "Falta VETCAT_TOKEN_CLAVE o mide menos de 32 bytes: la API no puede firmar el token de tenant");
      }
    } else if (!claves.containsKey(kid)) {
      throw new IllegalArgumentException(
          "La clave actual (" + kid + ") no está en vetcat.token.claves");
    }
  }

  /** Las claves que conoce el decodificador; la actual siempre está. */
  public Map<String, String> clavesEfectivas() {
    return claves.isEmpty() ? Map.of(kid, clave) : claves;
  }
}
