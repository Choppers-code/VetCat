package com.vetcat.plataforma.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.entity.Plan;
import com.vetcat.catalogo.entity.UsuarioClinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.PlanRepository;
import com.vetcat.catalogo.repository.UsuarioClinicaRepository;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.repository.EsquemaClinicaRepository;
import com.vetcat.plataforma.repository.MigracionTenantRepository;
import java.time.DateTimeException;
import java.time.ZoneId;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * Alta de una clínica: registro en el catálogo, esquema, migración y administrador.
 *
 * <p>Si un paso falla dentro de la misma operación se deshace todo, para que no quede una clínica a
 * medias (CLI-001). Lo que quede pendiente por una caída del proceso lo repara la reconciliación
 * (ADR-0010).
 */
@Service
public class AprovisionamientoClinicaService {

  private static final Logger LOG = LoggerFactory.getLogger(AprovisionamientoClinicaService.class);

  private final ClinicaRepository clinicas;
  private final PlanRepository planes;
  private final UsuarioClinicaRepository membresias;
  private final MigracionTenantRepository estados;
  private final EsquemaClinicaRepository esquemas;
  private final MigradorTenant migrador;
  private final RegistroAdministrador administradores;
  private final AuditoriaService auditoria;

  public AprovisionamientoClinicaService(
      ClinicaRepository clinicas,
      PlanRepository planes,
      UsuarioClinicaRepository membresias,
      MigracionTenantRepository estados,
      EsquemaClinicaRepository esquemas,
      MigradorTenant migrador,
      RegistroAdministrador administradores,
      AuditoriaService auditoria) {
    this.clinicas = clinicas;
    this.planes = planes;
    this.membresias = membresias;
    this.estados = estados;
    this.esquemas = esquemas;
    this.migrador = migrador;
    this.administradores = administradores;
    this.auditoria = auditoria;
  }

  public ClinicaResponse aprovisionar(AltaClinicaRequest alta) {
    return aprovisionar(alta, null);
  }

  /**
   * Alta con la auditoría del actor dentro del mismo intento que se deshace si algo falla: no queda
   * una clínica creada sin su traza.
   */
  public ClinicaResponse aprovisionar(AltaClinicaRequest alta, UUID actor) {
    validar(alta);
    Plan plan = planDe(alta.planId());
    Clinica nueva = new Clinica(alta.nombre().strip(), alta.zonaHoraria());
    if (plan != null) {
      nueva.setPlanId(plan.getId());
    }
    clinicas.save(nueva);
    // El esquema lo genera la base: se relee para no duplicar la regla en la aplicación.
    String esquema = clinicas.findById(nueva.getId()).orElseThrow().getEsquema();
    try {
      estados.registrarPendiente(esquema);
      migrador.aplicar(esquema);
      UUID administrador =
          administradores.registrar(
              nueva.getId(), alta.nombreAdministrador(), alta.correoAdministrador());
      membresias.save(
          new UsuarioClinica(
              administrador, nueva.getId(), "clinica_admin", alta.nombreAdministrador()));
      if (actor != null) {
        auditoria.registrar(
            actor,
            AccionDePlataforma.ALTA_CLINICA,
            nueva.getId(),
            "Alta de la clínica " + nueva.getNombre());
      }
      return new ClinicaResponse(nueva.getId(), nueva.getNombre(), esquema, nueva.getEstado());
    } catch (RuntimeException e) {
      deshacer(nueva.getId(), esquema);
      throw e;
    }
  }

  private Plan planDe(Long planId) {
    if (planId == null) {
      return null;
    }
    return planes
        .findById(planId)
        .filter(Plan::isActivo)
        .orElseThrow(PlanNoDisponibleException::new);
  }

  private static void validar(AltaClinicaRequest alta) {
    if (alta.nombre() == null || alta.nombre().isBlank()) {
      throw new ClinicaInvalidaException("El nombre de la clínica es obligatorio");
    }
    if (alta.correoAdministrador() == null || alta.correoAdministrador().isBlank()) {
      throw new ClinicaInvalidaException("El correo del administrador es obligatorio");
    }
    try {
      ZoneId.of(alta.zonaHoraria());
    } catch (DateTimeException | NullPointerException e) {
      throw new ClinicaInvalidaException("La zona horaria no es válida");
    }
  }

  /** Deshace en orden inverso lo creado por esta operación; un fallo aquí queda registrado. */
  private void deshacer(Long clinicaId, String esquema) {
    try {
      membresias.eliminarPorClinica(clinicaId);
      esquemas.eliminar(esquema);
      estados.eliminar(esquema);
      clinicas.deleteById(clinicaId);
    } catch (RuntimeException e) {
      LOG.error("No se pudo deshacer un alta fallida; la clínica requiere limpieza manual", e);
    }
  }
}
