package com.vetcat.citas.controller;

import com.vetcat.citas.dto.FranjaDisponibleResponse;
import com.vetcat.citas.service.DisponibilidadService;
import com.vetcat.shared.Sobre;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.time.LocalDate;
import java.util.List;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Validated
@RestController
@RequestMapping("/api/v1/disponibilidad")
public class DisponibilidadController {

  private final DisponibilidadService disponibilidad;

  public DisponibilidadController(DisponibilidadService disponibilidad) {
    this.disponibilidad = disponibilidad;
  }

  @GetMapping
  public Sobre<List<FranjaDisponibleResponse>> consultar(
      @RequestParam @NotNull @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fecha,
      @RequestParam @NotNull @Positive Long veterinarioId,
      @RequestParam @NotNull @Positive Long consultorioId,
      @RequestParam @NotNull @Min(1) @Max(1440) Integer duracionMinutos) {
    return Sobre.ok(disponibilidad.calcular(fecha, veterinarioId, consultorioId, duracionMinutos));
  }
}
