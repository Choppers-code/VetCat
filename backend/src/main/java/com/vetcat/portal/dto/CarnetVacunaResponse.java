package com.vetcat.portal.dto;

import java.time.LocalDate;

/** Una dosis del carnet del cliente (POR-003): sin lote, sin aplicador y sin versiones. */
public record CarnetVacunaResponse(
    Long vacunaId,
    String vacunaNombre,
    LocalDate fechaAplicacion,
    LocalDate proximaDosis,
    boolean vencida) {}
