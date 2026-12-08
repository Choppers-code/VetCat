package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.CitaAgendaResponse;
import com.vetcat.citas.dto.CitaRequest;
import com.vetcat.citas.dto.CitaResponse;
import com.vetcat.citas.dto.SolicitudCancelacionPendienteResponse;
import com.vetcat.citas.dto.SolicitudCancelacionRequest;
import com.vetcat.citas.dto.SolicitudCancelacionResponse;
import com.vetcat.citas.dto.VeterinarioResponse;
import com.vetcat.citas.entity.BloqueoAgenda;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.entity.HorarioConsultorio;
import com.vetcat.citas.entity.HorarioVeterinario;
import com.vetcat.citas.entity.SolicitudCancelacionCita;
import com.vetcat.citas.repository.BloqueoAgendaRepository;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.citas.repository.HorarioConsultorioRepository;
import com.vetcat.citas.repository.HorarioVeterinarioRepository;
import com.vetcat.citas.repository.SolicitudCancelacionCitaRepository;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.notificaciones.service.EventoAviso;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import jakarta.persistence.PersistenceException;
import java.sql.SQLException;
import java.time.Clock;
import java.time.DateTimeException;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.TemporalAdjusters;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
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

  /** AGE-007: el personal cancela desde los mismos estados desde los que reprograma. */
  private static final Set<String> ESTADOS_CANCELABLES = ESTADOS_REPROGRAMABLES;

  private final CitaRepository citas;
  private final ConsultorioRepository consultorios;
  private final HorarioConsultorioRepository horarios;
  private final HorarioVeterinarioRepository horariosVeterinario;
  private final BloqueoAgendaRepository bloqueos;
  private final CatalogoFachada catalogo;
  private final MascotaFachada mascotas;
  private final PropietarioFachada propietarios;
  private final SolicitudCancelacionCitaRepository solicitudesCancelacion;
  private final AvisosDeAgenda avisos;
  private final VerificadorDePlan planes;
  private final Clock reloj;

  public CitasService(
      CitaRepository citas,
      ConsultorioRepository consultorios,
      HorarioConsultorioRepository horarios,
      HorarioVeterinarioRepository horariosVeterinario,
      BloqueoAgendaRepository bloqueos,
      CatalogoFachada catalogo,
      MascotaFachada mascotas,
      PropietarioFachada propietarios,
      SolicitudCancelacionCitaRepository solicitudesCancelacion,
      AvisosDeAgenda avisos,
      VerificadorDePlan planes,
      Clock reloj) {
    this.citas = citas;
    this.consultorios = consultorios;
    this.horarios = horarios;
    this.horariosVeterinario = horariosVeterinario;
    this.bloqueos = bloqueos;
    this.catalogo = catalogo;
    this.mascotas = mascotas;
    this.propietarios = propietarios;
    this.solicitudesCancelacion = solicitudesCancelacion;
    this.avisos = avisos;
    this.planes = planes;
    this.reloj = reloj;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public List<CitaAgendaResponse> consultarAgenda(
      String desde, String hasta, Long veterinarioId, Long consultorioId) {
    if ((veterinarioId != null && veterinarioId <= 0)
        || (consultorioId != null && consultorioId <= 0)) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "Los filtros deben ser identificadores válidos");
    }
    long clinicaId =
        TenantContext.actual()
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    RangoAgenda rango = rango(desde, hasta, zona);
    return citas
        .buscarAgenda(clinicaId, rango.desde(), rango.hasta(), veterinarioId, consultorioId)
        .stream()
        .map(fila -> CitaAgendaResponse.de(fila, zona))
        .toList();
  }

  /** Una cita de la agenda, para abrirla desde un aviso (NOT-009). La ve quien ve la agenda. */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public CitaAgendaResponse consultarCita(long id) {
    long clinicaId =
        TenantContext.actual()
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    return citas
        .buscarEnAgenda(clinicaId, id)
        .map(fila -> CitaAgendaResponse.de(fila, zona))
        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita"));
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public List<VeterinarioResponse> veterinarios() {
    long clinicaId =
        TenantContext.actual()
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    return catalogo.veterinariosActivos(clinicaId).stream()
        .map(
            veterinario ->
                new VeterinarioResponse(
                    veterinario.id(), veterinario.keycloakId(), veterinario.nombre()))
        .toList();
  }

  private RangoAgenda rango(String desde, String hasta, ZoneId zona) {
    if (desde == null && hasta == null) {
      LocalDate lunes =
          reloj
              .instant()
              .atZone(zona)
              .toLocalDate()
              .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
      return new RangoAgenda(
          lunes.atStartOfDay(zona).toInstant(), lunes.plusWeeks(1).atStartOfDay(zona).toInstant());
    }
    if (desde == null || hasta == null) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "Indica ambos límites del rango");
    }
    try {
      Instant inicio = aInstanteLocal(desde, zona);
      Instant fin = aInstanteLocal(hasta, zona);
      if (!inicio.isBefore(fin)) {
        throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El rango debe terminar después de iniciar");
      }
      return new RangoAgenda(inicio, fin);
    } catch (DateTimeException excepcion) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "Las fechas deben ser válidas en la zona horaria de la clínica");
    }
  }

  private static Instant aInstanteLocal(String fecha, ZoneId zona) {
    LocalDateTime local = LocalDateTime.parse(fecha);
    List<ZoneOffset> offsets = zona.getRules().getValidOffsets(local);
    if (offsets.size() != 1) {
      throw new DateTimeException("La hora local es ambigua o no existe");
    }
    return local.atOffset(offsets.getFirst()).toInstant();
  }

  private record RangoAgenda(Instant desde, Instant hasta) {}

  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario', 'cliente')")
  public CitaResponse crear(CitaRequest request, Jwt identidad) {
    Cita cita = guardarNueva(request, identidad, null);
    if ("PERSONAL".equals(cita.getOrigen())) {
      avisos.cita(cita, EventoAviso.CITA_REGISTRADA);
    } else {
      avisos.citaSolicitada(cita);
    }
    return respuesta(cita);
  }

  @PreAuthorize("hasRole('veterinario')")
  public CitaResponse confirmar(long id, Jwt identidad) {
    Cita cita = citaParaVeterinario(id, identidad);
    validarEstado(cita, "PENDIENTE");
    cita.cambiarEstado("CONFIRMADA");
    citas.registrarCambio(id, "CITA_CONFIRMADA", uuidIdentidad(identidad.getSubject()));
    avisos.cita(cita, EventoAviso.CITA_CONFIRMADA);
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
    avisos.cita(nueva, EventoAviso.CITA_REPROGRAMADA);
    return respuesta(nueva);
  }

  private Cita guardarNueva(CitaRequest request, Jwt identidad, Long reprogramadaDe) {
    long clinicaId = TenantContext.actual().orElseThrow();
    UUID clienteKeycloakId = null;
    if (tieneRol(identidad, "cliente")) {
      planes.exigirFuncion(clinicaId, "portal_cliente");
      clienteKeycloakId = identidadCliente(identidad);
    }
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
    if (clienteKeycloakId != null) {
      propietarios.retenerVinculado(mascota.propietarioId(), clienteKeycloakId);
      citas.bloquearLimitePendientes(clienteKeycloakId);
      long pendientes =
          citas.countByClienteKeycloakIdAndEstadoAndOrigen(
              clienteKeycloakId, "PENDIENTE", "CLIENTE");
      if (pendientes >= 3) {
        throw error(
            HttpStatus.UNPROCESSABLE_CONTENT,
            "El máximo de 3 citas pendientes por cliente ya fue alcanzado");
      }
    }
    Instant inicio = request.inicio().toInstant();
    Instant fin = inicio.plus(Duration.ofMinutes(request.duracionMinutos()));
    if (inicio.isBefore(reloj.instant())) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "No se puede crear una cita en el pasado");
    }
    String tipo = request.tipo() == null ? "CONSULTORIO" : request.tipo();
    Long consultorioId;
    String direccion;
    if ("DOMICILIO".equals(tipo)) {
      planes.exigirFuncion(clinicaId, "visitas_domicilio");
      if (request.direccion() == null || request.direccion().isBlank()) {
        throw error(
            HttpStatus.UNPROCESSABLE_CONTENT,
            "La dirección es obligatoria para una cita a domicilio");
      }
      if (request.consultorioId() != null) {
        throw error(
            HttpStatus.UNPROCESSABLE_CONTENT, "Una cita a domicilio no debe indicar consultorio");
      }
      consultorioId = null;
      direccion = request.direccion().strip();
      validarBloqueos(null, request.veterinarioId(), inicio, fin);
    } else if ("CONSULTORIO".equals(tipo)) {
      if (request.consultorioId() == null) {
        throw error(
            HttpStatus.UNPROCESSABLE_CONTENT,
            "El consultorio es obligatorio para una cita en consultorio");
      }
      if (request.direccion() != null && !request.direccion().isBlank()) {
        throw error(
            HttpStatus.UNPROCESSABLE_CONTENT, "Una cita en consultorio no debe indicar dirección");
      }
      consultorioId = request.consultorioId();
      direccion = null;
      Consultorio consultorio =
          consultorios
              .findById(consultorioId)
              .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró el consultorio"));
      if (!consultorio.isActivo()) {
        throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El consultorio está dado de baja");
      }
      validarBloqueos(consultorioId, request.veterinarioId(), inicio, fin);
      validarHorario(consultorioId, inicio, fin, zona);
    } else {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "Tipo de cita no válido");
    }
    validarHorarioVeterinario(request.veterinarioId(), inicio, fin, zona);

    try {
      Cita cita =
          new Cita(
              request.mascotaId(),
              request.veterinarioId(),
              consultorioId,
              tipo,
              direccion,
              inicio,
              fin,
              opcional(request.motivo()),
              clienteKeycloakId == null ? "PERSONAL" : "CLIENTE");
      cita.setReprogramadaDe(reprogramadaDe);
      if (clienteKeycloakId != null) {
        cita.asignarCliente(clienteKeycloakId);
      }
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

  @PreAuthorize("hasRole('cliente')")
  public SolicitudCancelacionResponse solicitarCancelacion(
      long citaId, SolicitudCancelacionRequest request, Jwt identidad) {
    long clinicaId = TenantContext.actual().orElseThrow();
    planes.exigirFuncion(clinicaId, "portal_cliente");
    UUID cliente = identidadCliente(identidad);
    Cita cita =
        citas
            .findForUpdateById(citaId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita"));
    // Es suya si la pidió o si la mascota es de un propietario vinculado a su cuenta: las citas
    // que registra el personal no llevan cliente_keycloak_id.
    if (!cliente.equals(cita.getClienteKeycloakId())
        && !propietarios.mascotaEsDelCliente(cita.getMascotaId(), cliente)) {
      throw error(HttpStatus.NOT_FOUND, "No se encontró la cita");
    }
    Instant limite = cita.getInicio().minus(Duration.ofHours(5));
    if (reloj.instant().isAfter(limite)) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "Solo se puede solicitar la cancelación con al menos 5 horas de anticipación");
    }
    Optional<SolicitudCancelacionCita> existente =
        solicitudesCancelacion.findByCitaIdAndEstado(citaId, "PENDIENTE");
    if (existente.isPresent()) {
      SolicitudCancelacionCita solicitud = existente.get();
      // Un reintento no duplica el aviso: la clave de deduplicación es la solicitud.
      avisos.solicitudPendiente(cita, solicitud);
      return respuestaSolicitud(solicitud);
    }
    if (!"PENDIENTE".equals(cita.getEstado()) && !"CONFIRMADA".equals(cita.getEstado())) {
      throw error(HttpStatus.CONFLICT, "La cita ya no admite solicitud de cancelación");
    }
    SolicitudCancelacionCita solicitud =
        solicitudesCancelacion.saveAndFlush(
            new SolicitudCancelacionCita(
                citaId, cliente, opcional(request == null ? null : request.motivo())));
    avisos.solicitudPendiente(cita, solicitud);
    return respuestaSolicitud(solicitud);
  }

  /**
   * El personal cancela una cita con motivo (AGE-007); también sirve para rechazar una cita que
   * pidió el cliente. Un veterinario solo cancela las de su agenda. Si había una solicitud de
   * cancelación pendiente, se cierra como aprobada (AGE-009).
   */
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public CitaResponse cancelar(long id, SolicitudCancelacionRequest request, Jwt identidad) {
    Cita cita = obtenerParaActualizar(id);
    validarAgendaPropia(cita.getVeterinarioId(), identidad);
    if (!ESTADOS_CANCELABLES.contains(cita.getEstado())) {
      throw error(HttpStatus.CONFLICT, "La cita no se puede cancelar desde su estado actual");
    }
    UUID actor = uuidIdentidad(identidad.getSubject());
    long clinicaId = TenantContext.actual().orElseThrow();
    long miembroId =
        catalogo
            .miembroActivoId(clinicaId, actor, identidad.getClaimAsStringList("roles"))
            .orElseThrow(
                () -> error(HttpStatus.FORBIDDEN, "El usuario no pertenece a la clínica activa"));
    cita.cancelar(miembroId, request.motivo().strip());
    citas.save(cita);
    citas.registrarCambio(id, "CITA_CANCELADA", actor);
    avisos.cita(cita, EventoAviso.CITA_CANCELADA);
    solicitudesCancelacion
        .findByCitaIdAndEstado(id, "PENDIENTE")
        .ifPresent(
            solicitud -> {
              solicitud.resolver(
                  "APROBADA", miembroId, "La clínica canceló la cita", reloj.instant());
              solicitudesCancelacion.save(solicitud);
              avisos.solicitudResuelta(solicitud);
            });
    return respuesta(cita);
  }

  /** Solicitudes de cancelación pendientes de la agenda del veterinario (AGE-009). */
  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('veterinario')")
  public List<SolicitudCancelacionPendienteResponse> solicitudesDeCancelacionPendientes(
      Jwt identidad) {
    long clinicaId = TenantContext.actual().orElseThrow();
    Long veterinarioId =
        catalogo
            .veterinarioIdActivo(clinicaId, uuidIdentidad(identidad.getSubject()))
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "No se encontró al veterinario"));
    List<SolicitudCancelacionCita> pendientes =
        solicitudesCancelacion.pendientesDelVeterinario(veterinarioId);
    if (pendientes.isEmpty()) {
      return List.of();
    }
    ZoneId zona = zonaDeLaClinica();
    Map<Long, CitaAgendaResponse> porId = new HashMap<>();
    citas
        .buscarAgendaPorIds(
            clinicaId, pendientes.stream().map(SolicitudCancelacionCita::getCitaId).toList())
        .forEach(fila -> porId.put(fila.getId(), CitaAgendaResponse.de(fila, zona)));
    return pendientes.stream()
        .map(
            solicitud ->
                new SolicitudCancelacionPendienteResponse(
                    solicitud.getId(),
                    solicitud.getMotivo(),
                    solicitud.getCreadaEn() == null
                        ? null
                        : solicitud.getCreadaEn().atZone(zona).toOffsetDateTime(),
                    Optional.ofNullable(porId.get(solicitud.getCitaId()))
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita"))))
        .toList();
  }

  @PreAuthorize("hasRole('veterinario')")
  public SolicitudCancelacionResponse aprobarCancelacion(long citaId, Jwt identidad) {
    return resolverCancelacion(citaId, true, identidad);
  }

  @PreAuthorize("hasRole('veterinario')")
  public SolicitudCancelacionResponse rechazarCancelacion(
      long citaId, SolicitudCancelacionRequest request, Jwt identidad) {
    return resolverCancelacion(citaId, false, identidad, request);
  }

  private SolicitudCancelacionResponse resolverCancelacion(
      long citaId, boolean aprobar, Jwt identidad) {
    return resolverCancelacion(citaId, aprobar, identidad, null);
  }

  private SolicitudCancelacionResponse resolverCancelacion(
      long citaId, boolean aprobar, Jwt identidad, SolicitudCancelacionRequest request) {
    SolicitudCancelacionCita solicitud =
        solicitudesCancelacion
            .findFirstByCitaIdOrderByIdDesc(citaId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la solicitud"));
    Cita cita =
        citas
            .findForUpdateById(citaId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró la cita"));
    long clinicaId = TenantContext.actual().orElseThrow();
    UUID veterinario = identidadCliente(identidad);
    Long resueltaPor =
        catalogo
            .veterinarioIdActivo(clinicaId, veterinario)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "No se encontró al veterinario"));
    if (!cita.getVeterinarioId().equals(resueltaPor)) {
      throw error(HttpStatus.FORBIDDEN, "La cita pertenece a otro veterinario");
    }
    if (!solicitud.estaPendiente()) {
      return respuestaSolicitud(solicitud);
    }
    Instant ahora = reloj.instant();
    if (aprobar) {
      solicitud.resolver("APROBADA", resueltaPor, "Cancelación aprobada", ahora);
      cita.cancelar(resueltaPor, solicitud.getMotivo());
      citas.save(cita);
    } else {
      String motivo =
          request == null || request.motivo() == null
              ? "Solicitud rechazada"
              : request.motivo().strip();
      solicitud.resolver("RECHAZADA", resueltaPor, motivo, ahora);
    }
    solicitudesCancelacion.save(solicitud);
    avisos.solicitudResuelta(solicitud);
    return respuestaSolicitud(solicitud);
  }

  private static SolicitudCancelacionResponse respuestaSolicitud(
      SolicitudCancelacionCita solicitud) {
    return new SolicitudCancelacionResponse(
        solicitud.getId(),
        solicitud.getCitaId(),
        solicitud.getEstado(),
        solicitud.getMotivo(),
        solicitud.getResueltaEn());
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

  /** Misma regla que /disponibilidad: sin franja del veterinario no hay cita posible (CON-006). */
  private void validarHorarioVeterinario(
      Long veterinarioId, Instant inicio, Instant fin, ZoneId zona) {
    var inicioLocal = inicio.atZone(zona);
    var finLocal = fin.atZone(zona);
    List<HorarioVeterinario> efectivos =
        HorarioAgenda.efectivosVeterinario(
            horariosVeterinario.findByVeterinarioIdOrderById(veterinarioId),
            inicioLocal.toLocalDate());
    if (efectivos.isEmpty()) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "El veterinario no tiene horario laboral definido para esa fecha");
    }
    if (!HorarioAgenda.contieneVeterinario(efectivos, inicioLocal, finLocal)) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT,
          "La cita está fuera del horario laboral del veterinario");
    }
  }

  private void validarHorario(Long consultorioId, Instant inicio, Instant fin, ZoneId zona) {
    var inicioLocal = inicio.atZone(zona);
    var finLocal = fin.atZone(zona);
    List<HorarioConsultorio> efectivos =
        HorarioAgenda.efectivos(
            horarios.findByConsultorioIdOrderById(consultorioId), inicioLocal.toLocalDate());

    if (HorarioAgenda.cerrado(efectivos)) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "El consultorio está cerrado en esa fecha");
    }
    if (!HorarioAgenda.contiene(efectivos, inicioLocal, finLocal)) {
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

  private static boolean tieneRol(Jwt identidad, String rol) {
    return identidad != null
        && identidad.getClaimAsStringList("roles") != null
        && identidad.getClaimAsStringList("roles").contains(rol);
  }

  private static UUID identidadCliente(Jwt identidad) {
    try {
      return UUID.fromString(identidad == null ? "" : identidad.getSubject());
    } catch (IllegalArgumentException excepcion) {
      throw error(HttpStatus.UNAUTHORIZED, "La identidad del usuario no es válida");
    }
  }

  /** Inicio y fin en la zona horaria de la clínica, con su desplazamiento (como disponibilidad). */
  private CitaResponse respuesta(Cita cita) {
    ZoneId zona = zonaDeLaClinica();
    return new CitaResponse(
        cita.getId(),
        cita.getMascotaId(),
        cita.getVeterinarioId(),
        cita.getTipo(),
        cita.getConsultorioId(),
        cita.getDireccion(),
        cita.getInicio().atZone(zona).toOffsetDateTime(),
        cita.getFin().atZone(zona).toOffsetDateTime(),
        cita.getEstado(),
        cita.getMotivo(),
        cita.getReprogramadaDe());
  }

  private ZoneId zonaDeLaClinica() {
    return TenantContext.actual()
        .flatMap(clinicaId -> catalogo.zonaHorariaActiva(clinicaId))
        .orElse(ZoneOffset.UTC);
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
