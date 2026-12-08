package com.vetcat.vacunas.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.facturacion.service.CargosFachada;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import com.vetcat.vacunas.dto.VacunaAplicacionRequest;
import com.vetcat.vacunas.dto.VacunaAplicacionVersionRequest;
import com.vetcat.vacunas.dto.VacunaAplicadaResponse;
import com.vetcat.vacunas.entity.VacunaAplicada;
import com.vetcat.vacunas.entity.VacunaAplicadaVersion;
import com.vetcat.vacunas.entity.VacunaCatalogo;
import com.vetcat.vacunas.repository.VacunaAplicadaRepository;
import com.vetcat.vacunas.repository.VacunaAplicadaVersionRepository;
import com.vetcat.vacunas.repository.VacunaCatalogoRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Objects;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Aplicación de vacunas (VAC-002 a VAC-004): calcula la próxima dosis, acepta un ajuste manual y
 * corrige con versiones. El actor sale del token y el intervalo se copia del catálogo al aplicar.
 */
@Service
@Transactional("tenantTransactionManager")
public class VacunasAplicacionesService {

  private final VacunaAplicadaRepository aplicaciones;
  private final VacunaAplicadaVersionRepository versiones;
  private final VacunaCatalogoRepository vacunas;
  private final MascotaFachada mascotas;
  private final CatalogoFachada catalogo;
  private final VerificadorDePlan planes;
  private final CargosFachada cargos;
  private final Clock reloj;

  public VacunasAplicacionesService(
      VacunaAplicadaRepository aplicaciones,
      VacunaAplicadaVersionRepository versiones,
      VacunaCatalogoRepository vacunas,
      MascotaFachada mascotas,
      CatalogoFachada catalogo,
      VerificadorDePlan planes,
      CargosFachada cargos,
      Clock reloj) {
    this.aplicaciones = aplicaciones;
    this.versiones = versiones;
    this.vacunas = vacunas;
    this.mascotas = mascotas;
    this.catalogo = catalogo;
    this.planes = planes;
    this.cargos = cargos;
    this.reloj = reloj;
  }

  /** Registra la aplicación con su versión 1 y calcula la próxima dosis (VAC-002 y VAC-003). */
  @PreAuthorize("hasRole('veterinario')")
  public VacunaAplicadaResponse registrar(VacunaAplicacionRequest peticion, UUID actor) {
    Contexto contexto = contexto(actor);
    VacunaCatalogo vacuna = exigirMascotaYVacuna(peticion.mascotaId(), peticion.vacunaId());
    exigirFechaNoFutura(peticion.fechaAplicacion(), contexto.zona());
    CalculoProximaDosis calculo =
        CalculoProximaDosis.de(
            peticion.fechaAplicacion(), vacuna.getIntervaloDias(), peticion.proximaDosis());

    VacunaAplicada aplicacion =
        aplicaciones.saveAndFlush(
            new VacunaAplicada(
                peticion.mascotaId(),
                peticion.vacunaId(),
                peticion.fechaAplicacion(),
                vacuna.getIntervaloDias(),
                calculo.calculada(),
                calculo.efectiva(),
                calculo.ajustada(),
                texto(peticion.lote()),
                texto(peticion.observaciones()),
                contexto.veterinarioId(),
                reloj.instant()));
    versiones.saveAndFlush(VacunaAplicadaVersion.de(aplicacion, 1, actor));
    dejarCargoPendiente(vacuna, peticion.mascotaId());
    return respuesta(aplicacion);
  }

  /**
   * Corrige con una versión nueva: exige la última versión como base y conserva las anteriores
   * (EXP-006). Dos correcciones desde la misma base: una gana y la otra recibe 409.
   */
  @PreAuthorize("hasRole('veterinario')")
  public VacunaAplicadaResponse corregir(
      long id, VacunaAplicacionVersionRequest peticion, UUID actor) {
    Contexto contexto = contexto(actor);
    VacunaAplicada aplicacion =
        aplicaciones.bloquear(id).orElseThrow(() -> noEncontrada("No se encontró la aplicación"));
    if (!Objects.equals(aplicacion.getMascotaId(), peticion.mascotaId())
        || !Objects.equals(aplicacion.getVacunaId(), peticion.vacunaId())) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "La mascota y la vacuna no cambian en una corrección");
    }
    int ultima = versiones.ultimoNumero(id);
    if (peticion.versionBase() != ultima) {
      throw error(
          HttpStatus.CONFLICT,
          "La aplicación ya tiene la versión " + ultima + "; vuelve a cargarla antes de corregir");
    }
    exigirMascotaYVacuna(peticion.mascotaId(), peticion.vacunaId());
    exigirFechaNoFutura(peticion.fechaAplicacion(), contexto.zona());
    // Recalcula con el intervalo guardado y valida el ajuste contra la fecha nueva.
    CalculoProximaDosis calculo =
        CalculoProximaDosis.de(
            peticion.fechaAplicacion(), aplicacion.getIntervaloDias(), peticion.proximaDosis());

    aplicacion.corregir(
        peticion.fechaAplicacion(),
        calculo.calculada(),
        calculo.efectiva(),
        calculo.ajustada(),
        texto(peticion.lote()),
        texto(peticion.observaciones()),
        contexto.veterinarioId(),
        ultima + 1,
        reloj.instant());
    aplicaciones.saveAndFlush(aplicacion);
    versiones.saveAndFlush(VacunaAplicadaVersion.de(aplicacion, ultima + 1, actor));
    return respuesta(aplicacion);
  }

  /**
   * VAC-006: con concepto vinculado y plan con ventas, deja un borrador para recepción. Sin
   * concepto o sin ventas no genera nada; si la creación falla, revierte toda la aplicación para no
   * dejar una dosis registrada sin su cargo.
   */
  private void dejarCargoPendiente(VacunaCatalogo vacuna, long mascotaId) {
    Long conceptoId = vacuna.getConceptoId();
    if (conceptoId == null) {
      return;
    }
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    if (!planes.incluyeFuncion(clinicaId, "ventas")) {
      return;
    }
    cargos.crearPendienteDeVacuna(conceptoId, mascotaId, mascotas.propietarioDe(mascotaId));
  }

  private VacunaCatalogo exigirMascotaYVacuna(long mascotaId, long vacunaId) {
    MascotaResponse mascota = mascotas.activa(mascotaId);
    VacunaCatalogo vacuna =
        vacunas.findById(vacunaId).orElseThrow(() -> noEncontrada("No se encontró la vacuna"));
    if (!vacuna.isActivo()) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "La vacuna está desactivada");
    }
    if (mascota.especie() != vacuna.getEspecie()) {
      throw error(
          HttpStatus.UNPROCESSABLE_CONTENT, "La vacuna no aplica a la especie de la mascota");
    }
    return vacuna;
  }

  private void exigirFechaNoFutura(LocalDate fecha, ZoneId zona) {
    if (fecha.isAfter(LocalDate.now(reloj.withZone(zona)))) {
      throw error(HttpStatus.UNPROCESSABLE_CONTENT, "La fecha de aplicación no puede ser futura");
    }
  }

  private Contexto contexto(UUID actor) {
    long clinicaId = TenantContext.actual().orElseThrow(TenantAusenteException::new);
    ZoneId zona =
        catalogo
            .zonaHorariaActiva(clinicaId)
            .orElseThrow(() -> error(HttpStatus.FORBIDDEN, "La clínica activa no está disponible"));
    long veterinarioId =
        catalogo
            .veterinarioIdActivo(clinicaId, actor)
            .orElseThrow(
                () -> error(HttpStatus.FORBIDDEN, "El veterinario no está activo en la clínica"));
    return new Contexto(veterinarioId, zona);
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

  private static String texto(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }

  private static VacunasException noEncontrada(String mensaje) {
    return new VacunasException(HttpStatus.NOT_FOUND, mensaje);
  }

  private static VacunasException error(HttpStatus estado, String mensaje) {
    return new VacunasException(estado, mensaje);
  }

  private record Contexto(long veterinarioId, ZoneId zona) {}
}
