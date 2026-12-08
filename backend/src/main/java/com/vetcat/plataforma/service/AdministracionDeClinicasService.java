package com.vetcat.plataforma.service;

import com.vetcat.catalogo.service.CatalogoFachada;
import com.vetcat.catalogo.service.CatalogoFachada.ClinicaAdministrativa;
import com.vetcat.plataforma.dto.AltaClinicaRequest;
import com.vetcat.plataforma.dto.BajaClinicaRequest;
import com.vetcat.plataforma.dto.ClinicaDetalleResponse;
import com.vetcat.plataforma.dto.ClinicaResponse;
import com.vetcat.plataforma.dto.EditarClinicaRequest;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import java.time.DateTimeException;
import java.time.ZoneId;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Escrituras de la consola de plataforma sobre las clínicas (CLI-001 a CLI-006).
 *
 * <p>Todo pasa por el catálogo global y nunca por el contexto de tenant. La baja solo cambia el
 * estado: no borra el esquema ni los datos clínicos.
 */
@Service
public class AdministracionDeClinicasService {

  private static final String ACTIVA = "ACTIVA";
  private static final String SUSPENDIDA = "SUSPENDIDA";
  private static final String BAJA = "BAJA";

  private final AprovisionamientoClinicaService aprovisionamiento;
  private final CatalogoFachada catalogo;
  private final ClinicasDePlataformaService consulta;
  private final AuditoriaService auditoria;

  public AdministracionDeClinicasService(
      AprovisionamientoClinicaService aprovisionamiento,
      CatalogoFachada catalogo,
      ClinicasDePlataformaService consulta,
      AuditoriaService auditoria) {
    this.aprovisionamiento = aprovisionamiento;
    this.catalogo = catalogo;
    this.consulta = consulta;
    this.auditoria = auditoria;
  }

  /**
   * Da de alta la clínica, su esquema y su administrador (CLI-001 y CLI-002). Sin transacción
   * propia: el aprovisionamiento ya deshace lo creado si algo falla.
   */
  public ClinicaResponse darDeAlta(AltaClinicaRequest datos, UUID actor) {
    return aprovisionamiento.aprovisionar(datos, actor);
  }

  /** Edita nombre, contacto y zona horaria; nunca datos clínicos (CLI-003). */
  @Transactional("catalogoTransactionManager")
  public ClinicaDetalleResponse editar(long clinicaId, EditarClinicaRequest datos, UUID actor) {
    ClinicaAdministrativa clinica = bloquear(clinicaId);
    String nombre = datos.nombre().strip();
    catalogo.editarDatosAdministrativos(
        clinicaId,
        nombre,
        textoOpcional(datos.correoContacto()),
        textoOpcional(datos.telefonoContacto()),
        zonaValida(datos.zonaHoraria()));
    auditoria.registrar(
        actor,
        AccionDePlataforma.EDICION_CLINICA,
        clinicaId,
        "Datos administrativos de " + clinica.nombre() + " actualizados");
    return consulta.detalle(clinicaId);
  }

  /**
   * Suspende una clínica activa; sus usuarios dejan de poder entrar, sin perder datos (CLI-004).
   */
  @Transactional("catalogoTransactionManager")
  public ClinicaDetalleResponse suspender(long clinicaId, UUID actor) {
    return cambiarEstado(clinicaId, Set.of(ACTIVA), SUSPENDIDA, actor);
  }

  /**
   * Reactiva una clínica suspendida; una dada de baja no se reactiva (CLI-005 y CLI-006).
   *
   * <p>No cambia la vigencia del plan: si sigue vencida fuera de gracia, la suspensión automática
   * volverá a suspenderla en el siguiente pase (PLA-007). Para que quede activa, registra el pago.
   */
  @Transactional("catalogoTransactionManager")
  public ClinicaDetalleResponse reactivar(long clinicaId, UUID actor) {
    return cambiarEstado(clinicaId, Set.of(SUSPENDIDA), ACTIVA, actor);
  }

  /** Da de baja una clínica tras confirmar su nombre; conserva esquema y datos (CLI-006). */
  @Transactional("catalogoTransactionManager")
  public ClinicaDetalleResponse darDeBaja(long clinicaId, BajaClinicaRequest datos, UUID actor) {
    ClinicaAdministrativa clinica = bloquear(clinicaId);
    if (!Set.of(ACTIVA, SUSPENDIDA).contains(clinica.estado())) {
      throw new TransicionDeClinicaInvalidaException(clinica.estado(), BAJA);
    }
    if (!clinica.nombre().strip().equals(datos.nombre().strip())) {
      throw new ClinicaInvalidaException("El nombre no coincide con el de la clínica");
    }
    return transicion(clinica, Set.of(ACTIVA, SUSPENDIDA), BAJA, actor);
  }

  private ClinicaDetalleResponse cambiarEstado(
      long clinicaId, Set<String> permitidos, String nuevo, UUID actor) {
    return transicion(bloquear(clinicaId), permitidos, nuevo, actor);
  }

  private ClinicaDetalleResponse transicion(
      ClinicaAdministrativa clinica, Set<String> permitidos, String nuevo, UUID actor) {
    String anterior = clinica.estado();
    if (!permitidos.contains(anterior)) {
      throw new TransicionDeClinicaInvalidaException(anterior, nuevo);
    }
    catalogo.cambiarEstado(clinica.id(), nuevo);
    auditoria.registrar(
        actor,
        AccionDePlataforma.CAMBIO_ESTADO_CLINICA,
        clinica.id(),
        "Estado de la clínica: " + anterior + " -> " + nuevo);
    return consulta.detalle(clinica.id());
  }

  private ClinicaAdministrativa bloquear(long clinicaId) {
    return catalogo.bloquearClinica(clinicaId).orElseThrow(ClinicaNoEncontradaException::new);
  }

  private static String zonaValida(String zona) {
    try {
      return ZoneId.of(zona).getId();
    } catch (DateTimeException | NullPointerException e) {
      throw new ClinicaInvalidaException("La zona horaria no es válida");
    }
  }

  private static String textoOpcional(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }
}
