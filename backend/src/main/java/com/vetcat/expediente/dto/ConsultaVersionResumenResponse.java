package com.vetcat.expediente.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Una versión en la lista: quién, cuándo y qué campos cambió respecto de la anterior. */
public record ConsultaVersionResumenResponse(
    int numero, UUID autorKeycloakId, Instant creadaEn, List<String> camposCambiados) {}
