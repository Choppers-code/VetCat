package com.vetcat.security;

import static org.springframework.security.config.http.SessionCreationPolicy.STATELESS;

import java.util.List;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

/**
 * Dos emisores, dos cadenas (ADR-0003).
 *
 * <p>El token de identidad de Keycloak solo abre `/api/v1/sesion/**` y `/api/v1/plataforma/**`,
 * salvo el login propio (`POST /api/v1/sesion`, `/renovar` y `/cerrar`), que es público porque
 * quien llama todavía no tiene token (ADR-0013). Todo lo demás exige el token de tenant, porque sin
 * `tenant_id` no hay esquema que resolver.
 */
@Configuration(proxyBeanMethods = false)
@EnableWebSecurity
@EnableMethodSecurity
public class SeguridadConfig {

  /**
   * Valida el token de identidad contra el JWKS del realm. En pruebas y en local no se llama al
   * endpoint: solo se usa si llega un token con ese emisor.
   */
  @Bean
  public JwtDecoder decodificadorDeIdentidad(
      @Value("${vetcat.identidad.jwk-set-uri}") String jwkSetUri,
      @Value("${vetcat.identidad.emisor}") String emisor) {
    NimbusJwtDecoder decodificador = NimbusJwtDecoder.withJwkSetUri(jwkSetUri).build();
    decodificador.setJwtValidator(JwtValidators.createDefaultWithIssuer(emisor));
    return decodificador;
  }

  /**
   * CORS de la consola web (ADR-0004): un solo origen, sin credenciales, porque los tokens viajan
   * en la cabecera `Authorization`. Nunca `*`.
   */
  @Bean
  public CorsConfigurationSource corsConfigurationSource(
      @Value("${vetcat.consola.origen}") String origen) {
    CorsConfiguration configuracion = new CorsConfiguration();
    configuracion.setAllowedOrigins(List.of(origen));
    configuracion.setAllowedMethods(List.of("GET", "POST", "PUT", "DELETE"));
    configuracion.setAllowedHeaders(List.of("Authorization", "Content-Type"));
    configuracion.setExposedHeaders(List.of("Retry-After"));
    configuracion.setAllowCredentials(false);
    configuracion.setMaxAge(3600L);
    UrlBasedCorsConfigurationSource fuente = new UrlBasedCorsConfigurationSource();
    fuente.registerCorsConfiguration("/api/**", configuracion);
    return fuente;
  }

  /** Sesión y plataforma: se autentican con el token de identidad de Keycloak. */
  @Bean
  @Order(1)
  public SecurityFilterChain cadenaDeIdentidad(
      HttpSecurity http,
      @Qualifier("decodificadorDeIdentidad") JwtDecoder decodificador,
      ManejadorDeErroresDeSeguridad errores)
      throws Exception {
    http.securityMatcher("/api/v1/sesion", "/api/v1/sesion/**", "/api/v1/plataforma/**")
        .cors(Customizer.withDefaults())
        .authorizeHttpRequests(
            reglas ->
                reglas
                    // Login propio (ADR-0013): público; las credenciales o el refresco
                    // van en el cuerpo y se validan en el controlador.
                    .requestMatchers(
                        HttpMethod.POST,
                        "/api/v1/sesion",
                        "/api/v1/sesion/renovar",
                        "/api/v1/sesion/cerrar")
                    .permitAll()
                    .anyRequest()
                    .authenticated())
        .oauth2ResourceServer(
            recurso ->
                recurso
                    .jwt(
                        jwt ->
                            jwt.decoder(decodificador)
                                .jwtAuthenticationConverter(ConversionDeRoles.deIdentidad()))
                    .authenticationEntryPoint(errores))
        .exceptionHandling(
            manejo -> manejo.authenticationEntryPoint(errores).accessDeniedHandler(errores))
        .csrf(AbstractHttpConfigurer::disable)
        .sessionManagement(sesion -> sesion.sessionCreationPolicy(STATELESS));
    return http.build();
  }

  /** Todo lo demás: exige el token de tenant, y con él los roles de esa clínica. */
  @Bean
  @Order(2)
  public SecurityFilterChain cadenaDeNegocio(
      HttpSecurity http,
      @Qualifier("decodificadorDeTokenTenant") JwtDecoder decodificador,
      ManejadorDeErroresDeSeguridad errores)
      throws Exception {
    http.cors(Customizer.withDefaults())
        .authorizeHttpRequests(
            reglas ->
                reglas
                    // La app consulta su versión mínima antes de iniciar sesión.
                    .requestMatchers("/api/v1/app/version")
                    .permitAll()
                    // Salud para el HEALTHCHECK y el balanceador: solo dice UP o DOWN, sin
                    // detalles. El resto de actuator no se expone (application.yml).
                    .requestMatchers("/actuator/health", "/actuator/health/**")
                    .permitAll()
                    .anyRequest()
                    .authenticated())
        .oauth2ResourceServer(
            recurso ->
                recurso
                    .jwt(
                        jwt ->
                            jwt.decoder(decodificador)
                                .jwtAuthenticationConverter(ConversionDeRoles.deTenant()))
                    .authenticationEntryPoint(errores))
        .exceptionHandling(
            manejo -> manejo.authenticationEntryPoint(errores).accessDeniedHandler(errores))
        .csrf(AbstractHttpConfigurer::disable)
        .sessionManagement(sesion -> sesion.sessionCreationPolicy(STATELESS));
    return http.build();
  }
}
