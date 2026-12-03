package com.vetcat.planes.dto;

import java.time.LocalDate;

/**
 * Vigencia del plan tal como la ve la clínica (PLA-005 y PLA-007).
 *
 * @param hasta último día cubierto por un pago; {@code null} si no hay pagos
 * @param diasRestantes días que faltan; negativo si ya venció
 * @param enGracia vencida pero dentro de la gracia: se muestra el aviso y todo sigue funcionando
 * @param vencida el último pago ya venció
 */
public record VigenciaResponse(
    LocalDate hasta, long diasRestantes, boolean enGracia, boolean vencida) {}
