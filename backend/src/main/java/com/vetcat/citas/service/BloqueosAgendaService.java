package com.vetcat.citas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.citas.dto.BloqueoRequest;
import com.vetcat.citas.dto.BloqueoResponse;
import com.vetcat.citas.entity.BloqueoAgenda;
import com.vetcat.citas.entity.Consultorio;
import com.vetcat.citas.repository.BloqueoAgendaRepository;
import com.vetcat.citas.repository.ConsultorioRepository;
import com.vetcat.shared.AgendaException;
import com.vetcat.tenancy.TenantContext;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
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

  public BloqueosAgendaService(
      BloqueoAgendaRepository bloqueos,
      ConsultorioRepository consultorios,
      CatalogoFachada catalogo) {
    this.bloqueos = bloqueos;
    this.consultorios = consultorios;
    this.catalogo = catalogo;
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

    return bloqueos
        .buscarActivos(desde.toInstant(), hasta.toInstant(), consultorioFiltro, veterinarioFiltro)
        .stream()
        .map(BloqueosAgendaService::respuesta)
        .toList();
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

    BloqueoAgenda bloqueo =
        new BloqueoAgenda(
            veterinarioId,
            consultorioId,
            request.inicio().toInstant(),
            request.fin().toInstant(),
            request.motivo().strip());
    return respuesta(bloqueos.saveAndFlush(bloqueo));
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
    return respuesta(bloqueos.saveAndFlush(bloqueo));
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

  private static BloqueoResponse respuesta(BloqueoAgenda bloqueo) {
    return new BloqueoResponse(
        bloqueo.getId(),
        bloqueo.getVeterinarioId(),
        bloqueo.getConsultorioId(),
        bloqueo.getInicio(),
        bloqueo.getFin(),
        bloqueo.getMotivo(),
        bloqueo.isActivo());
  }

  private static AgendaException error(HttpStatus estado, String mensaje) {
    return new AgendaException(estado, mensaje);
  }
}
