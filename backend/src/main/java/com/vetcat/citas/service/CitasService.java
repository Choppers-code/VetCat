package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.CitaRequest;
import com.vetcat.citas.dto.CitaResponse;
import com.vetcat.citas.entity.BloqueoAgenda;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.entity.HorarioConsultorio;
import com.vetcat.citas.repository.BloqueoAgendaRepository;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.citas.repository.HorarioConsultorioRepository;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import jakarta.persistence.PersistenceException;
import java.sql.SQLException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.PessimisticLockingFailureException;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional("tenantTransactionManager")
public class CitasService {

  private static final Set<String> ESTADOS_REPROGRAMABLES =
      Set.of("PENDIENTE", "CONFIRMADA", "NO_ASISTIO");

  private final CitaRepository citas;
  private final ConsultorioRepository consultorios;
  private final HorarioConsultorioRepository horarios;
  private final BloqueoAgendaRepository bloqueos;
  private final CatalogoFachada catalogo;
  private final MascotaFachada mascotas;
  private final PropietarioFachada propietarios;

  public CitasService(
      CitaRepository citas,
      ConsultorioRepository consultorios,
      HorarioConsultorioRepository horarios,
      BloqueoAgendaRepository bloqueos,
      CatalogoFachada catalogo,
      MascotaFachada mascotas,
      PropietarioFachada propietarios) {
    this.citas = citas;
    this.consultorios = consultorios;
    this.horarios = horarios;
    this.bloqueos = bloqueos;
    this.catalogo = catalogo;
    this.mascotas = mascotas;
    this.propietarios = propietarios;
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public CitaResponse crear(CitaRequest request, Jwt identidad) {
    return respuesta(guardarNueva(request, identidad, null));
  }

  @PreAuthorize("hasRole('veterinario')")
  public CitaResponse confirmar(long id, Jwt identidad) {
    Cita cita = citaParaVeterinario(id, identidad);
    validarEstado(cita, "PENDIENTE");
    cita.cambiarEstado("CONFIRMADA");
    citas.registrarCambio(id, "CITA_CONFIRMADA", uuidIdentidad(identidad.getSubject()));
    return respuesta(cita);
  }

  @PreAuthorize("hasRole('veterinario')")
  public CitaResponse marcarNoAsistio(long id, Jwt identidad) {
    Cita cita = citaParaVeterinario(id, identidad);
    validarEstado(cita, "CONFIRMADA");
    if (cita.getInicio().isAfter(Instant.now())) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "No se puede marcar como no asistida antes del inicio de la cita");
    }
    cita.cambiarEstado("NO_ASISTIO");
    citas.registrarCambio(id, "CITA_NO_ASISTIO", uuidIdentidad(identidad.getSubject()));
    return respuesta(cita);
  }

  @PreAuthorize("hasRole('veterinario')")
  public CitaResponse atender(long id, Jwt identidad) {
    Cita cita = citaParaVeterinario(id, identidad);
    validarEstado(cita, "CONFIRMADA");
    boolean consultaCerrada =
        citas.tieneConsultaCerrada(id, cita.getMascotaId(), uuidIdentidad(identidad.getSubject()));
    if (!consultaCerrada) {
      throw error(
          HttpStatus.CONFLICT, "La cita solo puede marcarse atendida con una consulta cerrada");
    }
    cita.cambiarEstado("ATENDIDA");
    citas.registrarCambio(id, "CITA_ATENDIDA", uuidIdentidad(identidad.getSubject()));
    return respuesta(cita);
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public CitaResponse reprogramar(long id, CitaRequest request, Jwt identidad) {
    Cita original = obtenerParaActualizar(id);
    if (!ESTADOS_REPROGRAMABLES.contains(original.getEstado())) {
      throw error(HttpStatus.CONFLICT, "La cita no se puede reprogramar desde su estado actual");
    }
    validarAgendaPropia(original.getVeterinarioId(), identidad);
    UUID actor = uuidIdentidad(identidad.getSubject());
    if (!"NO_ASISTIO".equals(original.getEstado())) {
      long clinicaId = TenantContext.actual().orElseThrow();
      long miembroId =
          catalogo
              .miembroActivoId(clinicaId, actor, identidad.getClaimAsStringList("roles"))
              .orElseThrow(
                  () -> error(HttpStatus.FORBIDDEN, "El usuario no pertenece a la clínica activa"));
      original.cancelarPorReprogramacion(miembroId);
      citas.flush();
      citas.registrarCambio(id, "CITA_CANCELADA_POR_REPROGRAMACION", actor);
    } else {
      citas.registrarCambio(id, "CITA_REPROGRAMADA", actor);
    }
    Cita nueva = guardarNueva(request, identidad, id);
    citas.registrarCambio(nueva.getId(), "CITA_CREADA_POR_REPROGRAMACION", actor);
    return respuesta(nueva);
  }

  private Cita guardarNueva(CitaRequest request, Jwt identidad, Long reprogramadaDe) {
    long clinicaId = TenantContext.actual().orElseThrow();
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    catalogo
        .keycloakIdDeVeterinarioActivo(clinicaId, request.veterinarioId())
        .orElseThrow(
            () ->
                error(HttpStatus.NOT_FOUND, "No se encontró un veterinario activo en la clínica"));
    validarAgendaPropia(request.veterinarioId(), identidad);

    MascotaResponse mascota = mascotas.activa(request.mascotaId());
    propietarios.retenerActivo(mascota.propietarioId());
    Consultorio consultorio =
        consultorios
            .findById(request.consultorioId())
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró el consultorio"));
    if (!consultorio.isActivo()) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El consultorio está dado de baja");
    }

    Instant inicio = request.inicio().toInstant();
    Instant fin = inicio.plus(Duration.ofMinutes(request.duracionMinutos()));
    if (inicio.isBefore(Instant.now())) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "No se puede crear una cita en el pasado");
    }
    validarBloqueos(request.consultorioId(), request.veterinarioId(), inicio, fin);
    validarHorario(request.consultorioId(), inicio, fin, zona);

    try {
      Cita cita =
          new Cita(
              request.mascotaId(),
              request.veterinarioId(),
              request.consultorioId(),
              "CONSULTORIO",
              null,
              inicio,
              fin,
              opcional(request.motivo()),
              "PERSONAL");
      cita.setReprogramadaDe(reprogramadaDe);
      return citas.saveAndFlush(cita);
    } catch (DataIntegrityViolationException
        | PessimisticLockingFailureException
        | PersistenceException excepcion) {
      if (contieneEmpalme(excepcion)) {
        throw error(HttpStatus.CONFLICT, "La franja ya está ocupada por otra cita");
      }
      throw excepcion;
    }
  }

  private Cita citaParaVeterinario(long id, Jwt identidad) {
    Cita cita = obtenerParaActualizar(id);
    validarVeterinarioAsignado(cita.getVeterinarioId(), identidad);
    return cita;
  }

  private Cita obtenerParaActualizar(long id) {
    return citas
        .findForUpdateById(id)
        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita"));
  }

  private void validarEstado(Cita cita, String estadoEsperado) {
    if (!estadoEsperado.equals(cita.getEstado())) {
      throw error(
          HttpStatus.CONFLICT,
          "No se puede realizar la transición desde el estado " + cita.getEstado());
    }
  }

  private void validarAgendaPropia(long veterinarioId, Jwt identidad) {
    List<String> roles = identidad.getClaimAsStringList("roles");
    if (roles.contains("veterinario")
        && !roles.contains("clinica_admin")
        && !roles.contains("recepcionista")) {
      validarVeterinarioAsignado(veterinarioId, identidad);
    }
  }

  private void validarVeterinarioAsignado(long veterinarioId, Jwt identidad) {
    long clinicaId = TenantContext.actual().orElseThrow();
    UUID asignado =
        catalogo
            .keycloakIdDeVeterinarioActivo(clinicaId, veterinarioId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita en la clínica"));
    if (!asignado.equals(uuidIdentidad(identidad.getSubject()))) {
      throw error(HttpStatus.FORBIDDEN, "Un veterinario solo puede gestionar su propia agenda");
    }
  }

  private void validarBloqueos(
      Long consultorioId, Long veterinarioId, Instant inicio, Instant fin) {
    List<BloqueoAgenda> encontrados =
        bloqueos.buscarSolapados(consultorioId, veterinarioId, inicio, fin);
    if (!encontrados.isEmpty()) {
      BloqueoAgenda bloqueo = encontrados.getFirst();
      String destino = bloqueo.getConsultorioId() == null ? "del veterinario" : "del consultorio";
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "La cita cae dentro de un bloqueo " + destino + ": " + bloqueo.getMotivo());
    }
  }

  private void validarHorario(Long consultorioId, Instant inicio, Instant fin, ZoneId zona) {
    ZonedDateTime inicioLocal = inicio.atZone(zona);
    ZonedDateTime finLocal = fin.atZone(zona);
    LocalDate fecha = inicioLocal.toLocalDate();
    List<HorarioConsultorio> activos =
        horarios.findByConsultorioIdOrderById(consultorioId).stream()
            .filter(HorarioConsultorio::isActivo)
            .toList();
    List<HorarioConsultorio> excepciones =
        activos.stream().filter(horario -> fecha.equals(horario.getFechaExcepcion())).toList();
    List<HorarioConsultorio> efectivos =
        excepciones.isEmpty()
            ? activos.stream()
                .filter(horario -> horario.getDiaSemana() != null)
                .filter(horario -> horario.getDiaSemana() == fecha.getDayOfWeek().getValue())
                .toList()
            : excepciones;

    if (efectivos.stream().anyMatch(HorarioConsultorio::isEsCierre)) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El consultorio está cerrado en esa fecha");
    }
    boolean dentro =
        inicioLocal.toLocalDate().equals(finLocal.toLocalDate())
            && efectivos.stream()
                .anyMatch(
                    horario ->
                        !horario.isEsCierre()
                            && !inicioLocal.toLocalTime().isBefore(horario.getInicio())
                            && !finLocal.toLocalTime().isAfter(horario.getFin()));
    if (!dentro) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "La cita está fuera del horario efectivo del consultorio");
    }
  }

  private static UUID uuidIdentidad(String subject) {
    try {
      return UUID.fromString(subject);
    } catch (IllegalArgumentException excepcion) {
      throw error(HttpStatus.FORBIDDEN, "No se pudo validar la identidad del usuario");
    }
  }

  /**
   * Empalme detectado por PostgreSQL: violación de una {@code EXCLUDE} (23P01) o interbloqueo
   * (40P01). Dos reservas simultáneas que chocan en las dos restricciones (consultorio y
   * veterinario) se esperan entre sí y PostgreSQL cancela una con 40P01; la otra se guarda, así que
   * para la cancelada la franja sí está ocupada y responde 409, no 500 (#199).
   */
  private static boolean contieneEmpalme(Throwable excepcion) {
    for (Throwable causa = excepcion; causa != null; causa = causa.getCause()) {
      if (causa instanceof SQLException sql) {
        for (SQLException siguiente = sql;
            siguiente != null;
            siguiente = siguiente.getNextException()) {
          if ("23P01".equals(siguiente.getSQLState()) || "40P01".equals(siguiente.getSQLState())) {
            return true;
          }
        }
      }
    }
    return false;
  }

  private static String opcional(String texto) {
    return texto == null || texto.isBlank() ? null : texto.strip();
  }

  private static CitaResponse respuesta(Cita cita) {
    return new CitaResponse(
        cita.getId(),
        cita.getMascotaId(),
        cita.getVeterinarioId(),
        cita.getTipo(),
        cita.getConsultorioId(),
        cita.getInicio(),
        cita.getFin(),
        cita.getEstado(),
        cita.getMotivo(),
        cita.getReprogramadaDe());
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
