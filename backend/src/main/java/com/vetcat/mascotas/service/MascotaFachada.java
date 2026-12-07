package com.vetcat.mascotas.service;

import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.entity.Mascota;
import com.vetcat.mascotas.repository.MascotaRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Puerta del módulo de mascotas para los demás módulos: nadie usa su repositorio. */
@Service
@Transactional(value = "tenantTransactionManager", readOnly = true)
public class MascotaFachada {

  private final MascotaRepository mascotas;
  private final VerificacionDeCitas citas;
  private final Clock reloj;

  public MascotaFachada(MascotaRepository mascotas, VerificacionDeCitas citas, Clock reloj) {
    this.mascotas = mascotas;
    this.citas = citas;
    this.reloj = reloj;
  }

  /**
   * Da de baja las mascotas activas de un propietario, dentro de la transacción que lo tiene
   * bloqueado (PRO-004).
   *
   * @throws CitasFuturasException si alguna tiene citas por venir; no cambia ninguna
   */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void darDeBajaDe(long propietarioId) {
    Set<Long> activas =
        mascotas.findByPropietarioIdAndActivoTrueOrderByNombreAscIdAsc(propietarioId).stream()
            .map(Mascota::getId)
            .collect(Collectors.toSet());
    if (activas.isEmpty()) {
      return;
    }
    citas.exigirNinguna(activas);
    Instant ahora = reloj.instant();
    activas.forEach(id -> mascotas.cambiarActivo(id, false, ahora));
  }

  /** Mascota activa de la clínica actual, sin exponer el repositorio a otros módulos. */
  public MascotaResponse activa(long id) {
    return mascotas
        .findById(id)
        .filter(Mascota::isActivo)
        .map(MascotaFachada::aRespuesta)
        .orElseThrow(MascotaNoEncontradaException::new);
  }

  /** Nombre de una mascota de la clínica activa, aunque ya esté dada de baja. */
  public String nombreDe(long id) {
    return mascotas
        .findById(id)
        .map(Mascota::getNombre)
        .orElseThrow(MascotaNoEncontradaException::new);
  }

  /** Si la mascota, activa o no, es de alguno de esos propietarios. */
  public boolean perteneceA(long id, Collection<Long> propietarioIds) {
    return mascotas
        .findById(id)
        .map(m -> propietarioIds.contains(m.getPropietarioId()))
        .orElse(false);
  }

  /** Indica si la mascota existe en la clínica activa, esté o no activa. */
  public boolean existe(long id) {
    return mascotas.existsById(id);
  }

  /** Propietario de una mascota activa o dada de baja, para cobros históricos (FAC-002). */
  public long propietarioDe(long id) {
    return mascotas
        .findById(id)
        .map(Mascota::getPropietarioId)
        .orElseThrow(MascotaNoEncontradaException::new);
  }

  /** La ficha muestra el peso de la consulta cerrada más reciente (PRO-006). */
  @Transactional(value = "tenantTransactionManager", propagation = Propagation.MANDATORY)
  public void actualizarPeso(long id, BigDecimal pesoKg) {
    mascotas.cambiarPeso(id, pesoKg, reloj.instant());
  }

  /** Mascotas activas de la clínica por id; las inactivas no están en el mapa. */
  public Map<Long, MascotaResponse> activasPorIds(Collection<Long> ids) {
    if (ids.isEmpty()) {
      return Map.of();
    }
    return mascotas.findAllById(ids).stream()
        .filter(Mascota::isActivo)
        .collect(Collectors.toMap(Mascota::getId, MascotaFachada::aRespuesta));
  }

  /** Mascotas activas de varios propietarios, agrupadas por propietario. */
  public Map<Long, List<MascotaResponse>> activasDe(Collection<Long> propietarioIds) {
    if (propietarioIds.isEmpty()) {
      return Map.of();
    }
    return mascotas.findByPropietarioIdInAndActivoTrueOrderByNombreAscIdAsc(propietarioIds).stream()
        .map(MascotaFachada::aRespuesta)
        .collect(Collectors.groupingBy(MascotaResponse::propietarioId));
  }

  /** Mascotas activas de la clínica: el uso del límite \`mascotas\` (PLA-003). */
  public long contarActivas() {
    return mascotas.countByActivoTrue();
  }

  public long contarCoincidencias(String texto, boolean incluirInactivos) {
    return mascotas.contarCoincidencias(texto, incluirInactivos);
  }

  /** Tramo de las mascotas cuyo nombre contiene el texto, ordenadas por nombre. */
  public List<MascotaResponse> coincidencias(
      String texto, boolean incluirInactivos, long desde, int limite) {
    return mascotas.coincidencias(texto, incluirInactivos, desde, limite).stream()
        .map(MascotaFachada::aRespuesta)
        .toList();
  }

  /** Mascotas activas de un propietario de la clínica activa. */
  public List<MascotaResponse> activasDe(long propietarioId) {
    return mascotas.findByPropietarioIdAndActivoTrueOrderByNombreAscIdAsc(propietarioId).stream()
        .map(MascotaFachada::aRespuesta)
        .toList();
  }

  static MascotaResponse aRespuesta(Mascota mascota) {
    return new MascotaResponse(
        mascota.getId(),
        mascota.getPropietarioId(),
        mascota.getNombre(),
        mascota.getEspecie(),
        mascota.getRaza(),
        mascota.getSexo(),
        mascota.getFechaNacimiento(),
        mascota.getPesoKg(),
        mascota.getNotas(),
        mascota.isActivo());
  }
}
