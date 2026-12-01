package com.vetcat.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.nimbusds.jwt.SignedJWT;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;

/** El token de tenant: claims, caducidad y firma. Sin base de datos ni contexto de Spring. */
class TokenTenantTest {

  private static final String CLAVE = "clave-de-prueba-con-mas-de-32-bytes-para-hmac-sha256";
  private static final String OTRA_CLAVE = "otra-clave-de-prueba-con-mas-de-32-bytes-para-hmac";
  // Relativo a la hora real: el decodificador valida con el reloj del sistema, así que un
  // instante fijo caduca en cuanto pasa su ventana y la prueba deja de significar nada.
  private static final Instant AHORA =
      Instant.now().truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
  private static final String USUARIO = "f1c2d3e4-0000-4000-8000-000000000001";

  private TokenTenantProperties propiedades;
  private JwtEncoder codificador;
  private TokenTenantService servicio;

  @BeforeEach
  void prepara() {
    propiedades =
        new TokenTenantProperties("vetcat-api", Duration.ofMinutes(15), CLAVE, "dev-1", Map.of());
    TokenTenantConfig configuracion = new TokenTenantConfig();
    codificador = configuracion.codificadorDeTokenTenant(propiedades);
    servicio =
        new TokenTenantService(
            propiedades,
            codificador,
            configuracion.decodificadorDeTokenTenant(propiedades),
            Clock.fixed(AHORA, ZoneOffset.UTC));
  }

  @Test
  void emite_el_subject_la_clinica_y_los_roles() {
    String token = servicio.emitir(USUARIO, 42L, List.of("veterinario", "clinica_admin"));

    TokenTenant leido = servicio.validar(token);

    assertThat(leido.sujeto()).isEqualTo(USUARIO);
    assertThat(leido.clinicaId()).isEqualTo(42L);
    assertThat(leido.roles()).containsExactly("veterinario", "clinica_admin");
  }

  @Test
  void el_token_dura_quince_minutos() throws Exception {
    SignedJWT jwt = SignedJWT.parse(servicio.emitir(USUARIO, 1L, List.of("cliente")));

    long segundos =
        jwt.getJWTClaimsSet().getExpirationTime().toInstant().getEpochSecond()
            - jwt.getJWTClaimsSet().getIssueTime().toInstant().getEpochSecond();

    assertThat(segundos).isEqualTo(15 * 60);
  }

  @Test
  void el_token_lleva_kid_para_poder_rotar_la_clave() throws Exception {
    SignedJWT jwt = SignedJWT.parse(servicio.emitir(USUARIO, 1L, List.of("cliente")));

    assertThat(jwt.getHeader().getKeyID()).isEqualTo("dev-1");
  }

  @Test
  void cada_token_lleva_un_jti_distinto() throws Exception {
    SignedJWT uno = SignedJWT.parse(servicio.emitir(USUARIO, 1L, List.of("cliente")));
    SignedJWT otro = SignedJWT.parse(servicio.emitir(USUARIO, 1L, List.of("cliente")));

    assertThat(uno.getJWTClaimsSet().getJWTID())
        .isNotBlank()
        .isNotEqualTo(otro.getJWTClaimsSet().getJWTID());
  }

  @Test
  void rechaza_un_token_firmado_con_otra_clave() {
    TokenTenantProperties otras =
        new TokenTenantProperties(
            "vetcat-api", Duration.ofMinutes(15), OTRA_CLAVE, "dev-1", Map.of());
    TokenTenantConfig configuracion = new TokenTenantConfig();
    TokenTenantService ajeno =
        new TokenTenantService(
            otras,
            configuracion.codificadorDeTokenTenant(otras),
            configuracion.decodificadorDeTokenTenant(otras),
            Clock.fixed(AHORA, ZoneOffset.UTC));
    String token = ajeno.emitir(USUARIO, 1L, List.of("cliente"));

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void rechaza_un_token_de_otro_emisor() {
    TokenTenantProperties otroEmisorProps =
        new TokenTenantProperties("otra-api", Duration.ofMinutes(15), CLAVE, "dev-1", Map.of());
    TokenTenantConfig configuracion = new TokenTenantConfig();
    TokenTenantService otroEmisor =
        new TokenTenantService(
            otroEmisorProps,
            configuracion.codificadorDeTokenTenant(otroEmisorProps),
            configuracion.decodificadorDeTokenTenant(otroEmisorProps),
            Clock.fixed(AHORA, ZoneOffset.UTC));
    String token = otroEmisor.emitir(USUARIO, 1L, List.of("cliente"));

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void rechaza_un_token_vencido() {
    TokenTenantService antiguo =
        new TokenTenantService(
            propiedades,
            codificador,
            new TokenTenantConfig().decodificadorDeTokenTenant(propiedades),
            Clock.fixed(Instant.parse("2020-01-01T10:00:00Z"), ZoneOffset.UTC));
    String token = antiguo.emitir(USUARIO, 1L, List.of("cliente"));

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void rechaza_un_token_sin_clinica() throws Exception {
    JwtClaimsSet sinClinica =
        JwtClaimsSet.builder()
            .issuer(propiedades.emisor())
            .subject(USUARIO)
            .issuedAt(AHORA)
            .expiresAt(AHORA.plus(Duration.ofMinutes(15)))
            .id(UUID.randomUUID().toString())
            .claim("roles", List.of("cliente"))
            .build();
    JwsHeader cabecera = JwsHeader.with(MacAlgorithm.HS256).keyId(propiedades.kid()).build();
    String token =
        codificador.encode(JwtEncoderParameters.from(cabecera, sinClinica)).getTokenValue();

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void no_emite_un_token_sin_roles() {
    assertThatThrownBy(() -> servicio.emitir(USUARIO, 1L, List.of()))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void acepta_un_token_firmado_con_la_clave_anterior() {
    Map<String, String> claves = Map.of("actual", CLAVE, "anterior", OTRA_CLAVE);
    TokenTenantService actual = servicioConClaves(claves, "actual");
    TokenTenantService anterior = servicioConClaves(claves, "anterior");

    String token = anterior.emitir(USUARIO, 7L, List.of("veterinario"));

    assertThat(actual.validar(token).clinicaId()).isEqualTo(7L);
  }

  @Test
  void rechaza_un_token_con_un_kid_desconocido() {
    TokenTenantService actual = servicioConClaves(Map.of("actual", CLAVE), "actual");
    TokenTenantService ajeno = servicioConClaves(Map.of("otro", OTRA_CLAVE), "otro");
    String token = ajeno.emitir(USUARIO, 1L, List.of("cliente"));

    assertThatThrownBy(() -> actual.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void rechaza_un_token_sin_exp() {
    JwtClaimsSet sinExp =
        JwtClaimsSet.builder()
            .issuer(propiedades.emisor())
            .subject(USUARIO)
            .issuedAt(AHORA)
            .id(UUID.randomUUID().toString())
            .claim("tenant_id", 1L)
            .claim("roles", List.of("cliente"))
            .build();
    String token = firmar(sinExp);

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  @Test
  void rechaza_un_token_sin_iat() {
    JwtClaimsSet sinIat =
        JwtClaimsSet.builder()
            .issuer(propiedades.emisor())
            .subject(USUARIO)
            .expiresAt(AHORA.plus(Duration.ofMinutes(15)))
            .id(UUID.randomUUID().toString())
            .claim("tenant_id", 1L)
            .claim("roles", List.of("cliente"))
            .build();
    String token = firmar(sinIat);

    assertThatThrownBy(() -> servicio.validar(token))
        .isInstanceOf(TokenTenantInvalidoException.class);
  }

  private String firmar(JwtClaimsSet reclamaciones) {
    JwsHeader cabecera = JwsHeader.with(MacAlgorithm.HS256).keyId(propiedades.kid()).build();
    return codificador.encode(JwtEncoderParameters.from(cabecera, reclamaciones)).getTokenValue();
  }

  private static TokenTenantService servicioConClaves(Map<String, String> claves, String kid) {
    TokenTenantProperties props =
        new TokenTenantProperties("vetcat-api", Duration.ofMinutes(15), null, kid, claves);
    TokenTenantConfig configuracion = new TokenTenantConfig();
    return new TokenTenantService(
        props,
        configuracion.codificadorDeTokenTenant(props),
        configuracion.decodificadorDeTokenTenant(props),
        Clock.fixed(AHORA, ZoneOffset.UTC));
  }
}
