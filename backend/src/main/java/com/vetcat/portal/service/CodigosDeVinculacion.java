package com.vetcat.portal.service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.Optional;

/**
 * Forma del código de vinculación: diez caracteres sin los que se confunden al leerlos (sin 0, O,
 * 1, I ni L), que la persona ve como {@code ABCDE-FGHJK}. En la base solo se guarda su SHA-256.
 */
final class CodigosDeVinculacion {

  private static final String ALFABETO = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
  private static final int LONGITUD = 10;
  private static final SecureRandom AZAR = new SecureRandom();

  private CodigosDeVinculacion() {}

  /** Código nuevo, normalizado y sin guion. */
  static String generar() {
    StringBuilder codigo = new StringBuilder(LONGITUD);
    for (int i = 0; i < LONGITUD; i++) {
      codigo.append(ALFABETO.charAt(AZAR.nextInt(ALFABETO.length())));
    }
    return codigo.toString();
  }

  /** Cómo se le muestra a la persona. */
  static String paraMostrar(String codigo) {
    return codigo.substring(0, LONGITUD / 2) + "-" + codigo.substring(LONGITUD / 2);
  }

  /**
   * Quita espacios y guiones y pasa a mayúsculas lo que escribió la persona. Vacío si no puede ser
   * un código: se trata igual que uno inexistente.
   */
  static Optional<String> normalizar(String escrito) {
    if (escrito == null) {
      return Optional.empty();
    }
    String limpio = escrito.replaceAll("[\\s-]", "").toUpperCase(java.util.Locale.ROOT);
    if (limpio.length() != LONGITUD || !limpio.chars().allMatch(c -> ALFABETO.indexOf(c) >= 0)) {
      return Optional.empty();
    }
    return Optional.of(limpio);
  }

  static String resumen(String codigoNormalizado) {
    try {
      byte[] digest =
          MessageDigest.getInstance("SHA-256")
              .digest(codigoNormalizado.getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest);
    } catch (NoSuchAlgorithmException e) {
      throw new IllegalStateException("SHA-256 no disponible", e);
    }
  }
}
