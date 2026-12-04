package com.vetcat.expediente.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Contenido clínico de una versión; solo se entrega por lecturas auditadas. */
public record ConsultaVersionResponse(
    int numero,
    UUID autorKeycloakId,
    Instant creadaEn,
    String motivo,
    BigDecimal pesoKg,
    BigDecimal temperaturaC,
    String anamnesis,
    String exploracion,
    List<String> diagnosticos,
    List<String> tratamientos,
    List<String> notas,
    List<MedicamentoResponse> medicamentos) {}
