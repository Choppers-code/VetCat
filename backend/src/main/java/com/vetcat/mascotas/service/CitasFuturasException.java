package com.vetcat.mascotas.service;

import com.vetcat.mascotas.service.ConsultaCitasFuturas.CitaFutura;
import java.util.List;
import java.util.stream.Collectors;

/** Hay citas por venir: el mensaje las lista para cancelarlas antes de la baja. */
public class CitasFuturasException extends RuntimeException {

  public CitasFuturasException(List<CitaFutura> citas) {
    super(
        citas.stream()
            .map(cita -> "cita %d (%s)".formatted(cita.id(), cita.inicio()))
            .collect(
                Collectors.joining(
                    ", ", "Hay citas futuras; cancélalas antes de dar de baja: ", "")));
  }
}
