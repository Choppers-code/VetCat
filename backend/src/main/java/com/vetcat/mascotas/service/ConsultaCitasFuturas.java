package com.vetcat.mascotas.service;

import java.time.Instant;
import java.util.List;
import java.util.Set;

/**
 * Punto de extensión de la agenda (PRO-004 y PRO-007): citas activas todavía por venir. La agenda
 * aporta su implementación como otro bean, sin tocar este módulo.
 */
public interface ConsultaCitasFuturas {

  List<CitaFutura> deMascotas(Set<Long> mascotaIds, Instant desde);

  record CitaFutura(long id, long mascotaId, Instant inicio) {}
}
