package com.vetcat.app.dto;

/**
 * Versión mínima de la app que el backend acepta.
 *
 * @param versionMinima versión mínima (semver); la app decide si debe actualizarse
 */
public record VersionAppResponse(String versionMinima) {}
