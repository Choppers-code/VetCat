package com.vetcat.portal.dto;

import com.vetcat.expediente.dto.MedicamentoResponse;
import java.time.OffsetDateTime;
import java.util.List;

/** Resumen de una consulta cerrada para su dueño (POR-004). */
public record ConsultaPortalResponse(
    Long id,
    OffsetDateTime fecha,
    String motivo,
    List<String> diagnosticos,
    List<String> tratamientos,
    List<MedicamentoResponse> medicamentos) {}
