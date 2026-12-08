package com.vetcat.citas.dto;

import java.util.UUID;

public record VeterinarioResponse(Long id, UUID keycloakId, String nombre) {}
