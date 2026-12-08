package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.FranjaDisponibleResponse;
import com.vetcat.citas.entity.BloqueoAgenda;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.entity.HorarioConsultorio;
import com.vetcat.citas.entity.HorarioVeterinario;
import com.vetcat.citas.repository.BloqueoAgendaRepository;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.citas.repository.HorarioConsultorioRepository;
import com.vetcat.citas.repository.HorarioVeterinarioRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional("tenantTransactionManager")
public class DisponibilidadService {

  private final HorarioConsultorioRepository horarios;
  private final HorarioVeterinarioRepository horariosVeterinario;
  private final ConsultorioRepository consultorios;
  private final BloqueoAgendaRepository bloqueos;
  private final CitaRepository citas;
  private final CatalogoFachada catalogo;

  public DisponibilidadService(
      HorarioConsultorioRepository horarios,
      HorarioVeterinarioRepository horariosVeterinario,
      ConsultorioRepository consultorios,
      BloqueoAgendaRepository bloqueos,
      CitaRepository citas,
      CatalogoFachada catalogo) {
    this.horarios = horarios;
    this.horariosVeterinario = horariosVeterinario;
    this.consultorios = consultorios;
    this.bloqueos = bloqueos;
    this.citas = citas;
    this.catalogo = catalogo;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public List<FranjaDisponibleResponse> calcular(
      LocalDate fecha, Long veterinarioId, Long consultorioId, Integer duracionMinutos) {
    return libres(fecha, veterinarioId, consultorioId, duracionMinutos);
  }

  /** El cálculo sin la regla de rol del personal: lo comparte {@link AgendaDelPortalFachada}. */
  public List<FranjaDisponibleResponse> libres(
      LocalDate fecha, Long veterinarioId, Long consultorioId, Integer duracionMinutos) {
    if (fecha == null
        || veterinarioId == null
        || veterinarioId <= 0
        || consultorioId == null
        || consultorioId <= 0
        || duracionMinutos == null
        || duracionMinutos < 1
        || duracionMinutos > 1440) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "Indica fecha, veterinario, consultorio y duración válidos");
    }

    long clinicaId =
        TenantContext.actual()
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    if (catalogo.keycloakIdDeVeterinarioActivo(clinicaId, veterinarioId).isEmpty()) {
      throw error(HttpStatus.NOT_FOUND, "No se encontró un veterinario activo en la clínica");
    }
    Consultorio consultorio =
        consultorios
            .findById(consultorioId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró el consultorio"));
    if (!consultorio.isActivo()) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El consultorio está dado de baja");
    }

    List<HorarioVeterinario> efectivosVeterinario =
        HorarioAgenda.efectivosVeterinario(
            horariosVeterinario.findByVeterinarioIdOrderById(veterinarioId), fecha);
    if (efectivosVeterinario.isEmpty()) {
      return List.of();
    }
    List<HorarioConsultorio> efectivos =
        HorarioAgenda.efectivos(horarios.findByConsultorioIdOrderById(consultorioId), fecha);
    if (efectivos.isEmpty() || HorarioAgenda.cerrado(efectivos)) {
      return List.of();
    }

    Instant inicioDia = fecha.atStartOfDay(zona).toInstant();
    Instant finDia = fecha.plusDays(1).atStartOfDay(zona).toInstant();
    List<BloqueoAgenda> bloqueosActivos =
        bloqueos.buscarSolapados(consultorioId, veterinarioId, inicioDia, finDia);
    List<Cita> citasOcupadas =
        citas.buscarOcupadas(inicioDia, finDia, consultorioId, veterinarioId);
    Instant ahora = Instant.now();
    Duration duracion = Duration.ofMinutes(duracionMinutos);
    List<FranjaDisponibleResponse> disponibles = new ArrayList<>();

    for (HorarioConsultorio horario : efectivos) {
      if (horario.isEsCierre()) {
        continue;
      }
      ZonedDateTime apertura = fecha.atTime(horario.getInicio()).atZone(zona);
      ZonedDateTime cierre = fecha.atTime(horario.getFin()).atZone(zona);
      if (!cierre.toInstant().isAfter(apertura.toInstant())) {
        continue;
      }
      for (ZonedDateTime inicio = apertura;
          !inicio.plus(duracion).toInstant().isAfter(cierre.toInstant());
          inicio = inicio.plus(duracion)) {
        Instant desde = inicio.toInstant();
        Instant hasta = desde.plus(duracion);
        if (desde.isBefore(ahora)
            || !HorarioAgenda.contieneVeterinario(
                efectivosVeterinario, inicio, inicio.plus(duracion))
            || bloqueado(bloqueosActivos, desde, hasta)
            || ocupado(citasOcupadas, desde, hasta)) {
          continue;
        }
        disponibles.add(
            new FranjaDisponibleResponse(
                inicio.toOffsetDateTime(), inicio.plus(duracion).toOffsetDateTime()));
      }
    }
    return disponibles.stream()
        .sorted(Comparator.comparing(FranjaDisponibleResponse::inicio))
        .toList();
  }

  private static boolean bloqueado(List<BloqueoAgenda> bloqueos, Instant inicio, Instant fin) {
    return bloqueos.stream()
        .anyMatch(bloqueo -> bloqueo.getInicio().isBefore(fin) && bloqueo.getFin().isAfter(inicio));
  }

  private static boolean ocupado(List<Cita> citas, Instant inicio, Instant fin) {
    return citas.stream()
        .anyMatch(cita -> cita.getInicio().isBefore(fin) && cita.getFin().isAfter(inicio));
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
