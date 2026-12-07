package com.vetcat.vacunas.service;

import com.vetcat.inventario.service.InventarioFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import com.vetcat.vacunas.dto.VacunaCatalogoRecepcionResponse;
import com.vetcat.vacunas.dto.VacunaCatalogoRequest;
import com.vetcat.vacunas.dto.VacunaCatalogoResponse;
import com.vetcat.vacunas.entity.VacunaCatalogo;
import com.vetcat.vacunas.repository.VacunaCatalogoRepository;
import java.util.List;
import java.util.Objects;
import org.hibernate.exception.ConstraintViolationException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional("tenantTransactionManager")
public class VacunasCatalogoService {

  private static final String CONCEPTO_FK = "vacuna_catalogo_concepto_fk";

  private final VacunaCatalogoRepository vacunas;
  private final VerificadorDePlan planes;
  private final InventarioFachada inventario;

  public VacunasCatalogoService(
      VacunaCatalogoRepository vacunas, VerificadorDePlan planes, InventarioFachada inventario) {
    this.vacunas = vacunas;
    this.planes = planes;
    this.inventario = inventario;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasAnyRole('clinica_admin', 'veterinario')")
  public List<VacunaCatalogoResponse> listarCatalogo() {
    return vacunas.findByActivoTrueOrderByEspecieAscNombreAscIdAsc().stream()
        .map(VacunasCatalogoService::respuesta)
        .toList();
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  @PreAuthorize("hasRole('recepcionista')")
  public List<VacunaCatalogoRecepcionResponse> listarParaRecepcion() {
    long clinicaId = clinicaActual();
    boolean tieneInventario = planes.incluyeFuncion(clinicaId, "inventario");
    return vacunas.findByActivoTrueOrderByEspecieAscNombreAscIdAsc().stream()
        .map(
            vacuna -> {
              Integer existencia =
                  tieneInventario && vacuna.getConceptoId() != null
                      ? inventario
                          .existenciaDeProducto(clinicaId, vacuna.getConceptoId())
                          .orElse(null)
                      : null;
              return new VacunaCatalogoRecepcionResponse(
                  vacuna.getNombre(), vacuna.getEspecie(), existencia);
            })
        .toList();
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'veterinario')")
  public VacunaCatalogoResponse crear(VacunaCatalogoRequest request) {
    validarRequest(request);
    if (request.conceptoId() != null) {
      exigirAdministracionDeConcepto();
      planes.exigirFuncion(clinicaActual(), "ventas");
    }
    VacunaCatalogo vacuna =
        new VacunaCatalogo(
            request.nombre().trim(),
            request.especie(),
            request.intervaloDias(),
            request.activo() == null || request.activo(),
            request.conceptoId());
    return guardar(vacuna);
  }

  @PreAuthorize("hasAnyRole('clinica_admin', 'veterinario')")
  public VacunaCatalogoResponse editar(long id, VacunaCatalogoRequest request) {
    validarRequest(request);
    VacunaCatalogo vacuna =
        vacunas
            .findById(id)
            .orElseThrow(
                () -> new VacunasException(HttpStatus.NOT_FOUND, "No se encontró la vacuna"));

    Long conceptoId = vacuna.getConceptoId();
    if (esClinicaAdmin()) {
      if (request.conceptoId() != null && !Objects.equals(request.conceptoId(), conceptoId)) {
        planes.exigirFuncion(clinicaActual(), "ventas");
      }
      conceptoId = request.conceptoId();
    } else if (request.conceptoId() != null && !Objects.equals(request.conceptoId(), conceptoId)) {
      exigirAdministracionDeConcepto();
    }

    vacuna.actualizar(
        request.nombre().trim(),
        request.especie(),
        request.intervaloDias(),
        request.activo() == null ? vacuna.isActivo() : request.activo(),
        conceptoId);
    return guardar(vacuna);
  }

  private VacunaCatalogoResponse guardar(VacunaCatalogo vacuna) {
    try {
      return respuesta(vacunas.saveAndFlush(vacuna));
    } catch (DataIntegrityViolationException excepcion) {
      if (esFkDeConcepto(excepcion)) {
        throw new VacunasException(
            HttpStatus.UNPROCESSABLE_ENTITY, "El concepto no existe en la clínica");
      }
      throw excepcion;
    }
  }

  private static boolean esFkDeConcepto(Throwable excepcion) {
    for (Throwable causa = excepcion; causa != null; causa = causa.getCause()) {
      if (causa instanceof ConstraintViolationException violacion
          && CONCEPTO_FK.equals(violacion.getConstraintName())) {
        return true;
      }
    }
    return false;
  }

  private static long clinicaActual() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  private static void validarRequest(VacunaCatalogoRequest request) {
    if (request == null) {
      throw new VacunasException(HttpStatus.UNPROCESSABLE_ENTITY, "Indica los datos de la vacuna");
    }
  }

  private static boolean esClinicaAdmin() {
    return SecurityContextHolder.getContext().getAuthentication().getAuthorities().stream()
        .anyMatch(autoridad -> "ROLE_clinica_admin".equals(autoridad.getAuthority()));
  }

  private static void exigirAdministracionDeConcepto() {
    if (!esClinicaAdmin()) {
      throw new VacunasException(
          HttpStatus.FORBIDDEN, "Solo clinica_admin puede asociar un concepto");
    }
  }

  private static VacunaCatalogoResponse respuesta(VacunaCatalogo vacuna) {
    return new VacunaCatalogoResponse(
        vacuna.getId(),
        vacuna.getNombre(),
        vacuna.getEspecie(),
        vacuna.getIntervaloDias(),
        vacuna.isActivo(),
        vacuna.getConceptoId());
  }
}
