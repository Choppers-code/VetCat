package com.vetcat.mascotas.service;

import java.time.Instant;
import java.util.List;
import java.util.Set;

/**
 * Citas activas todavía por venir de unas mascotas (PRO-004 y PRO-007). La implementa la agenda
 * ({@code CitasFuturasDeAgenda}); este módulo solo depende de la interfaz.
 */
public interface ConsultaCitasFuturas {

  List<CitaFutura> deMascotas(Set<Long> mascotaIds, Instant desde);

  record CitaFutura(long id, long mascotaId, Instant inicio) {}
}
