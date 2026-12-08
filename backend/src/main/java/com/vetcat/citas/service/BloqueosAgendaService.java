package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.BloqueoRequest;
import com.vetcat.citas.dto.BloqueoResponse;
import com.vetcat.citas.dto.CitaAgendaFila;
import com.vetcat.citas.dto.CitaDeBloqueoResponse;
import com.vetcat.citas.entity.BloqueoAgenda;
import com.vetcat.citas.entity.Cita;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.repository.BloqueoAgendaRepository;
import com.vetcat.citas.repository.CitaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.notificaciones.service.EventoAviso;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional("tenantTransactionManager")
public class BloqueosAgendaService {

  private final BloqueoAgendaRepository bloqueos;
  private final ConsultorioRepository consultorios;
  private final CatalogoFachada catalogo;
  private final CitaRepository citas;
  private final AvisosDeAgenda avisos;
  private final PropietarioFachada propietarios;

  public BloqueosAgendaService(
      BloqueoAgendaRepository bloqueos,
      ConsultorioRepository consultorios,
      CatalogoFachada catalogo,
      CitaRepository citas,
      AvisosDeAgenda avisos,
      PropietarioFachada propietarios) {
    this.bloqueos = bloqueos;
    this.consultorios = consultorios;
    this.catalogo = catalogo;
    this.citas = citas;
    this.avisos = avisos;
    this.propietarios = propietarios;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista', 'veterinario')")
  public List<BloqueoResponse> consultar(
      OffsetDateTime desde,
      OffsetDateTime hasta,
      Long consultorioId,
      Long veterinarioId,
      Jwt identidad) {
    if (desde == null || hasta == null || !hasta.isAfter(desde)) {
      throw error(HttpStatus.UNPROCESSABLE_ENTITY, "Indica un rango de fechas válido");
    }
    if ((consultorioId != null && consultorioId <= 0)
        || (veterinarioId != null && veterinarioId <= 0)) {
      throw error(
          HttpStatus.UNPROCESSABLE_ENTITY, "Los filtros deben ser identificadores positivos");
    }

    Long veterinarioFiltro = veterinarioId;
    Long consultorioFiltro = consultorioId;
    if (esVeterinarioSolo(identidad)) {
      Long propio = veterinarioPropio(identidad);
      if ((veterinarioId != null && !veterinarioId.equals(propio)) || consultorioId != null) {
        throw error(
            HttpStatus.FORBIDDEN, "Un veterinario solo puede consultar sus propios bloqueos");
      }
      veterinarioFiltro = propio;
      consultorioFiltro = null;
    }

    return respuestas(
        bloqueos.buscarActivos(
            desde.toInstant(), hasta.toInstant(), consultorioFiltro, veterinarioFiltro));
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'veterinario')")
  public BloqueoResponse crear(BloqueoRequest request, Jwt identidad) {
    if (request == null
        || (request.veterinarioId() == null) == (request.consultorioId() == null)
        || (request.veterinarioId() != null && request.veterinarioId() <= 0)
        || (request.consultorioId() != null && request.consultorioId() <= 0)
        || request.inicio() == null
        || request.fin() == null
        || !request.fin().isAfter(request.inicio())
        || request.motivo() == null
        || request.motivo().isBlank()
        || request.motivo().length() > 500) {
      throw error(HttpStatus.UNPROCESSABLE_ENTITY, "Indica un destino, rango y motivo válidos");
    }

    long clinicaId = clinicaActiva();
    Long veterinarioId = request.veterinarioId();
    Long consultorioId = request.consultorioId();
    if (veterinarioId != null) {
      if (esVeterinarioSinAdministrador(identidad)
          && !veterinarioId.equals(veterinarioPropio(identidad))) {
        throw error(HttpStatus.FORBIDDEN, "Un veterinario solo puede bloquear su propia agenda");
      }
      validarVeterinario(veterinarioId, clinicaId);
    } else {
      if (!esAdministrador(identidad)) {
        throw error(
            HttpStatus.FORBIDDEN, "Un veterinario no puede bloquear la agenda de un consultorio");
      }
      validarConsultorio(consultorioId);
    }

    Long miembro = null;
    try {
      miembro =
          catalogo.membresiaActiva(clinicaId, UUID.fromString(identidad.getSubject())).orElse(null);
    } catch (IllegalArgumentException ignorada) {
      miembro = null;
    }
    if (miembro == null) {
      throw error(HttpStatus.FORBIDDEN, "No se pudo validar la identidad del actor");
    }
    final Long canceladaPor = miembro;
    BloqueoAgenda bloqueo =
        new BloqueoAgenda(
            veterinarioId,
            consultorioId,
            request.inicio().toInstant(),
            request.fin().toInstant(),
            request.motivo().strip(),
            miembro);
    final Long bloqueoId = bloqueos.saveAndFlush(bloqueo).getId();
    List<Cita> activas =
        citas.buscarActivasSolapadas(
            bloqueo.getInicio(), bloqueo.getFin(), consultorioId, veterinarioId);
    final String motivoCancelacion = bloqueo.getMotivo();
    activas.forEach(cita -> cita.cancelarPorBloqueo(canceladaPor, motivoCancelacion, bloqueoId));
    citas.saveAllAndFlush(activas);
    // Mismo evento para todas: la clave de cada aviso es la cita, no el bloqueo.
    activas.forEach(cita -> avisos.cita(cita, EventoAviso.CITA_CANCELADA_POR_BLOQUEO));
    return respuestas(List.of(bloqueo)).getFirst();
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'veterinario')")
  public BloqueoResponse darDeBaja(long id, Jwt identidad) {
    BloqueoAgenda bloqueo =
        bloqueos
            .findByIdAndActivoTrue(id)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró el bloqueo"));
    if (esVeterinarioSinAdministrador(identidad)) {
      Long propio = veterinarioPropio(identidad);
      if (bloqueo.getVeterinarioId() == null || !bloqueo.getVeterinarioId().equals(propio)) {
        throw error(HttpStatus.FORBIDDEN, "Un veterinario solo puede dar de baja sus bloqueos");
      }
    }
    bloqueo.desactivar();
    return respuestas(List.of(bloqueos.saveAndFlush(bloqueo))).getFirst();
  }

  private void validarVeterinario(long veterinarioId, long clinicaId) {
    if (catalogo.keycloakIdDeVeterinarioActivo(clinicaId, veterinarioId).isEmpty()) {
      throw error(HttpStatus.NOT_FOUND, "No se encontró un veterinario activo en la clínica");
    }
  }

  private void validarConsultorio(long consultorioId) {
    Consultorio consultorio =
        consultorios
            .findById(consultorioId)
            .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "No se encontró el consultorio"));
    if (!consultorio.isActivo()) {
      throw error(HttpStatus.UNPROCESSABLE_ENTITY, "El consultorio está dado de baja");
    }
  }

  private Long veterinarioPropio(Jwt identidad) {
    String subject = identidad == null ? null : identidad.getSubject();
    try {
      if (subject == null) {
        throw new IllegalArgumentException();
      }
      UUID keycloakId = UUID.fromString(subject);
      return catalogo
          .veterinarioIdActivo(clinicaActiva(), keycloakId)
          .orElseThrow(
              () ->
                  error(
                      HttpStatus.FORBIDDEN,
                      "La identidad no corresponde a un veterinario activo de la clínica"));
    } catch (IllegalArgumentException excepcion) {
      throw error(HttpStatus.FORBIDDEN, "No se pudo validar la identidad del veterinario");
    }
  }

  private long clinicaActiva() {
    return TenantContext.actual()
        .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
  }

  private static boolean esAdministrador(Jwt identidad) {
    return tieneRol(identidad, "clinica_admin");
  }

  private static boolean esVeterinarioSolo(Jwt identidad) {
    return tieneRol(identidad, "veterinario")
        && !tieneRol(identidad, "clinica_admin")
        && !tieneRol(identidad, "recepcionista");
  }

  private static boolean esVeterinarioSinAdministrador(Jwt identidad) {
    return tieneRol(identidad, "veterinario") && !tieneRol(identidad, "clinica_admin");
  }

  private static boolean tieneRol(Jwt identidad, String rol) {
    return identidad != null
        && identidad.getClaimAsStringList("roles") != null
        && identidad.getClaimAsStringList("roles").contains(rol);
  }

  /**
   * Bloqueos con su autor y las citas que cancelaron. Resuelve nombres en lote: una consulta de
   * citas y una del catálogo para toda la lista, sin llamar a Keycloak por bloqueo (CON-009).
   */
  private List<BloqueoResponse> respuestas(List<BloqueoAgenda> encontrados) {
    if (encontrados.isEmpty()) {
      return List.of();
    }
    long clinicaId = clinicaActiva();
    ZoneId zona = catalogo.zonaHorariaActiva(clinicaId).orElse(ZoneOffset.UTC);
    Map<Long, List<Cita>> citasPorBloqueo =
        citas
            .findByBloqueoIdInOrderByInicio(encontrados.stream().map(BloqueoAgenda::getId).toList())
            .stream()
            .collect(Collectors.groupingBy(Cita::getBloqueoId));
    List<Long> citaIds =
        citasPorBloqueo.values().stream().flatMap(List::stream).map(Cita::getId).toList();
    Map<Long, CitaDeBloqueoResponse> detallePorCita = new HashMap<>();
    if (!citaIds.isEmpty()) {
      List<CitaAgendaFila> filas = citas.buscarAgendaPorIds(clinicaId, citaIds);
      Set<Long> conCuenta =
          propietarios.conCuentaVinculada(
              filas.stream()
                  .map(CitaAgendaFila::getPropietarioId)
                  .filter(Objects::nonNull)
                  .collect(Collectors.toSet()));
      filas.forEach(
          fila ->
              detallePorCita.put(
                  fila.getId(),
                  new CitaDeBloqueoResponse(
                      fila.getId(),
                      fila.getMascotaId(),
                      fila.getMascotaNombre(),
                      fila.getPropietarioId(),
                      fila.getPropietarioNombre(),
                      fila.getConsultorioId(),
                      fila.getConsultorioNombre(),
                      fila.getInicio().atZone(zona).toOffsetDateTime(),
                      fila.getFin().atZone(zona).toOffsetDateTime(),
                      fila.getEstado(),
                      !conCuenta.contains(fila.getPropietarioId()))));
    }
    Set<Long> autores =
        encontrados.stream()
            .map(BloqueoAgenda::getCreadoPor)
            .filter(Objects::nonNull)
            .collect(Collectors.toSet());
    Map<Long, String> nombres = catalogo.nombresDeMiembros(clinicaId, autores);
    return encontrados.stream()
        .map(
            bloqueo -> {
              List<CitaDeBloqueoResponse> detalle =
                  citasPorBloqueo.getOrDefault(bloqueo.getId(), List.of()).stream()
                      .map(cita -> detallePorCita.get(cita.getId()))
                      .filter(Objects::nonNull)
                      .toList();
              return new BloqueoResponse(
                  bloqueo.getId(),
                  bloqueo.getVeterinarioId(),
                  bloqueo.getConsultorioId(),
                  bloqueo.getInicio(),
                  bloqueo.getFin(),
                  bloqueo.getMotivo(),
                  bloqueo.isActivo(),
                  bloqueo.getCreadoPor(),
                  bloqueo.getCreadoPor() == null ? null : nombres.get(bloqueo.getCreadoPor()),
                  detalle.size(),
                  detalle);
            })
        .toList();
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
