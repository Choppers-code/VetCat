package com.vetcat.vacunas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.expediente.service.AuditoriaClinicaFachada;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.mascotas.service.MascotaNoEncontradaException;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import com.vetcat.vacunas.VacunasProperties;
import com.vetcat.vacunas.dto.VacunaAlertaResponse;
import com.vetcat.vacunas.dto.VacunaAlertaResponse.Estado;
import com.vetcat.vacunas.dto.VacunaAplicadaResponse;
import com.vetcat.vacunas.entity.VacunaAplicada;
import com.vetcat.vacunas.repository.VacunaAplicadaRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lecturas clínicas de vacunas: cartilla de una mascota (VAC-005) y alertas de dosis vencidas o
 * próximas (VAC-007). Cada lectura se audita en la misma transacción (RNF-AUD-002).
 */
@Service
@Transactional("tenantTransactionManager")
public class VacunasConsultasService {

  private final VacunaAplicadaRepository aplicaciones;
  private final MascotaFachada mascotas;
  private final PropietarioFachada propietarios;
  private final CatalogoFachada catalogo;
  private final AuditoriaClinicaFachada auditoria;
  private final VacunasProperties propiedades;
  private final Clock reloj;

  public VacunasConsultasService(
      VacunaAplicadaRepository aplicaciones,
      MascotaFachada mascotas,
      PropietarioFachada propietarios,
      CatalogoFachada catalogo,
      AuditoriaClinicaFachada auditoria,
      VacunasProperties propiedades,
      Clock reloj) {
    this.aplicaciones = aplicaciones;
    this.mascotas = mascotas;
    this.propietarios = propietarios;
    this.catalogo = catalogo;
    this.auditoria = auditoria;
    this.propiedades = propiedades;
    this.reloj = reloj;
  }

  /**
   * Cartilla de una mascota, activa o dada de baja, desde la foto vigente de cada aplicación y sin
   * versiones antiguas; los grupos van por vacuna y en orden inverso (VAC-005).
   */
  @PreAuthorize("hasAnyRole('veterinario', 'clinica_admin')")
  public List<VacunaAplicadaResponse> cartilla(long mascotaId, UUID actor) {
    if (!mascotas.existe(mascotaId)) {
      throw new MascotaNoEncontradaException();
    }
    List<VacunaAplicadaResponse> cartilla =
        aplicaciones.cartillaDe(mascotaId).stream()
            .map(VacunasConsultasService::respuesta)
            .toList();
    auditoria.registrar(actor, "CARTILLA_LEIDA", "mascota", mascotaId);
    return cartilla;
  }

  /**
   * Dosis vigente de cada mascota activa y vacuna, con propietario activo, cuando su próxima dosis
   * ya venció o cae dentro de los días configurados; la fecha más antigua primero (VAC-007).
   */
  @PreAuthorize("hasAnyRole('veterinario', 'clinica_admin')")
  public List<VacunaAlertaResponse> alertas(UUID actor) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(
                () ->
                    new VacunasException(
                        HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    LocalDate hoy = LocalDate.now(reloj.withZone(zona));
    List<VacunaAplicadaRepository.FilaAlerta> dosis =
        aplicaciones.dosisPorVencer(hoy.plusDays(propiedades.diasAlerta()));
    Map<Long, MascotaResponse> mascotasActivas =
        mascotas.activasPorIds(
            dosis.stream()
                .map(VacunaAplicadaRepository.FilaAlerta::getMascotaId)
                .collect(Collectors.toSet()));
    Map<Long, String> propietariosActivos =
        propietarios.nombresActivos(
            mascotasActivas.values().stream()
                .map(MascotaResponse::propietarioId)
                .collect(Collectors.toSet()));

    List<VacunaAlertaResponse> alertas = new ArrayList<>();
    for (VacunaAplicadaRepository.FilaAlerta fila : dosis) {
      MascotaResponse mascota = mascotasActivas.get(fila.getMascotaId());
      if (mascota == null) {
        continue;
      }
      String propietario = propietariosActivos.get(mascota.propietarioId());
      if (propietario == null) {
        continue;
      }
      int diasRestantes = (int) ChronoUnit.DAYS.between(hoy, fila.getProximaDosis());
      alertas.add(
          new VacunaAlertaResponse(
              mascota.id(),
              mascota.propietarioId(),
              mascota.nombre(),
              propietario,
              fila.getVacunaId(),
              fila.getVacunaNombre(),
              fila.getProximaDosis(),
              diasRestantes,
              diasRestantes < 0 ? Estado.VENCIDA : Estado.PROXIMA));
    }
    auditoria.registrar(actor, "ALERTAS_VACUNAS_LEIDAS", "clinica", clinicaId);
    return alertas;
  }

  private static VacunaAplicadaResponse respuesta(VacunaAplicada aplicacion) {
    return new VacunaAplicadaResponse(
        aplicacion.getId(),
        aplicacion.getMascotaId(),
        aplicacion.getVacunaId(),
        aplicacion.getFechaAplicacion(),
        aplicacion.getVeterinarioId(),
        aplicacion.getLote(),
        aplicacion.getObservaciones(),
        aplicacion.getProximaDosisCalculada(),
        aplicacion.getProximaDosis(),
        aplicacion.isProximaDosisAjustada(),
        aplicacion.getVersion());
  }
}
