package com.vetcat.expediente.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.List;

/**
 * Contenido completo de una versión nueva. {@code versionBase} es la última versión que conocía
 * quien guarda, 0 si la consulta está recién abierta (EXP-002 y EXP-006).
 */
public record ConsultaVersionRequest(
    @NotNull(message = "La versión base es obligatoria") @Min(0) Integer versionBase,
    String motivo,
    @DecimalMin(value = "0", inclusive = false, message = "El peso debe ser positivo")
        @Digits(integer = 3, fraction = 2, message = "El peso admite hasta 999.99 kg")
        BigDecimal pesoKg,
    @DecimalMin(value = "0", inclusive = false, message = "La temperatura debe ser positiva")
        @Digits(integer = 3, fraction = 1, message = "La temperatura admite hasta 999.9 °C")
        BigDecimal temperaturaC,
    String anamnesis,
    String exploracion,
    List<@NotBlank(message = "El diagnóstico no puede estar vacío") String> diagnosticos,
    List<@NotBlank(message = "El tratamiento no puede estar vacío") String> tratamientos,
    List<@NotBlank(message = "La nota no puede estar vacía") String> notas,
    List<@Valid @NotNull MedicamentoRequest> medicamentos) {

  public ConsultaVersionRequest {
    diagnosticos = diagnosticos == null ? List.of() : diagnosticos;
    tratamientos = tratamientos == null ? List.of() : tratamientos;
    notas = notas == null ? List.of() : notas;
    medicamentos = medicamentos == null ? List.of() : medicamentos;
  }
}
