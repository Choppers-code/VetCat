package com.vetcat.sesion.dto;

/**
 * Tokens que Keycloak emitió para la persona ya autenticada.
 *
 * <p>La consola los guarda en memoria y la app en el almacén seguro (ADR-0013). La API no los
 * registra ni los persiste.
 *
 * @param acceso token de acceso para llamar a la API
 * @param refresco token para renovar la sesión
 * @param idToken token de identidad (contiene el perfil)
 * @param segundosDeVida vigencia del token de acceso
 * @param segundosDeVidaDelRefresco vigencia del token de refresco
 * @param tipo tipo del token, normalmente Bearer
 */
public record SesionResponse(
    String acceso,
    String refresco,
    String idToken,
    long segundosDeVida,
    long segundosDeVidaDelRefresco,
    String tipo) {}
