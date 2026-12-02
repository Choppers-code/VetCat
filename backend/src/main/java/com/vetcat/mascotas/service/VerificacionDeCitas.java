package com.vetcat.mascotas.service;

import com.vetcat.mascotas.service.ConsultaCitasFuturas.CitaFutura;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import org.springframework.stereotype.Component;

/** Impide una baja mientras alguna fuente de la agenda informe citas por venir. */
@Component
public class VerificacionDeCitas {

  private final List<ConsultaCitasFuturas> consultas;
  private final Clock reloj;

  public VerificacionDeCitas(List<ConsultaCitasFuturas> consultas, Clock reloj) {
    this.consultas = consultas;
    this.reloj = reloj;
  }

  /**
   * @throws CitasFuturasException con las citas que hay que cancelar antes
   */
  void exigirNinguna(Set<Long> mascotaIds) {
    Instant ahora = reloj.instant();
    List<CitaFutura> pendientes =
        consultas.stream()
            .flatMap(consulta -> consulta.deMascotas(mascotaIds, ahora).stream())
            .toList();
    if (!pendientes.isEmpty()) {
      throw new CitasFuturasException(pendientes);
    }
  }
}
