package com.vetcat.security;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.jwk.JWK;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.OctetSequenceKey;
import com.nimbusds.jose.jwk.source.ImmutableJWKSet;
import com.nimbusds.jose.jwk.source.JWKSource;
import com.nimbusds.jose.proc.JWSVerificationKeySelector;
import com.nimbusds.jose.proc.SecurityContext;
import com.nimbusds.jwt.proc.BadJWTException;
import com.nimbusds.jwt.proc.DefaultJWTProcessor;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;

/** Piezas del token de tenant: firma, validación y reloj. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(TokenTenantProperties.class)
public class TokenTenantConfig {

  /**
   * Firma HMAC del token de tenant con la clave actual. El {@code JWKSet} lleva también las
   * anteriores, pero la cabecera del token elige la actual por {@code kid}.
   */
  @Bean
  public JwtEncoder codificadorDeTokenTenant(TokenTenantProperties propiedades) {
    return new NimbusJwtEncoder(origenDeClaves(propiedades));
  }

  /**
   * Acepta los tokens firmados con cualquiera de las claves configuradas, eligiendo por el {@code
   * kid} de la cabecera, y exige además {@code exp} e {@code iat}.
   */
  @Bean
  public JwtDecoder decodificadorDeTokenTenant(TokenTenantProperties propiedades) {
    JWSVerificationKeySelector<SecurityContext> selector =
        new JWSVerificationKeySelector<>(JWSAlgorithm.HS256, origenDeClaves(propiedades));
    DefaultJWTProcessor<SecurityContext> procesador = new DefaultJWTProcessor<>();
    procesador.setJWSKeySelector(selector);
    // Se comprueba sobre los claims crudos de Nimbus: el decoder de Spring rellena `iat` con la
    // hora actual cuando el token no lo trae, así que después ya no se puede distinguir.
    procesador.setJWTClaimsSetVerifier(
        (reclamaciones, contexto) -> {
          if (reclamaciones.getExpirationTime() == null) {
            throw new BadJWTException("El token no trae exp");
          }
          if (reclamaciones.getIssueTime() == null) {
            throw new BadJWTException("El token no trae iat");
          }
        });
    NimbusJwtDecoder decodificador = new NimbusJwtDecoder(procesador);
    decodificador.setJwtValidator(JwtValidators.createDefaultWithIssuer(propiedades.emisor()));
    return decodificador;
  }

  @Bean
  public Clock relojDelSistema() {
    return Clock.systemUTC();
  }

  private static JWKSource<SecurityContext> origenDeClaves(TokenTenantProperties propiedades) {
    List<JWK> claves = new ArrayList<>();
    propiedades
        .clavesEfectivas()
        .forEach(
            (kid, clave) ->
                claves.add(
                    new OctetSequenceKey.Builder(claveDe(clave))
                        .algorithm(JWSAlgorithm.HS256)
                        .keyID(kid)
                        .build()));
    return new ImmutableJWKSet<>(new JWKSet(claves));
  }

  private static SecretKeySpec claveDe(String clave) {
    return new SecretKeySpec(clave.getBytes(StandardCharsets.UTF_8), "HmacSHA256");
  }
}
