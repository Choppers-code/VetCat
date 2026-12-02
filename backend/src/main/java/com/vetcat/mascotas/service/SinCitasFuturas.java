package com.vetcat.mascotas.service;

import java.time.Instant;
import java.util.List;
import java.util.Set;
import org.springframework.stereotype.Component;

/** Respuesta mientras la agenda no aporte la suya: ninguna cita. */
@Component
class SinCitasFuturas implements ConsultaCitasFuturas {

  @Override
  public List<CitaFutura> deMascotas(Set<Long> mascotaIds, Instant desde) {
    return List.of();
  }
}
