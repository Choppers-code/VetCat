package com.vetcat.mascotas.service;

import com.vetcat.mascotas.dto.MascotaActualizacionRequest;
import com.vetcat.mascotas.dto.MascotaRequest;
import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.entity.Mascota;
import com.vetcat.mascotas.repository.MascotaRepository;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.time.Clock;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Registro, edición y ficha de las mascotas de la clínica activa (PRO-005, PRO-006, PRO-008). */
@Service
@Transactional("tenantTransactionManager")
public class MascotaService {

  private final MascotaRepository mascotas;
  private final PropietarioFachada propietarios;
  private final VerificadorDePlan planes;

  private final VerificacionDeCitas citas;
  private final Clock reloj;

  public MascotaService(
      MascotaRepository mascotas,
      PropietarioFachada propietarios,
      VerificadorDePlan planes,
      VerificacionDeCitas citas,
      Clock reloj) {
    this.mascotas = mascotas;
    this.propietarios = propietarios;
    this.planes = planes;
    this.citas = citas;
    this.reloj = reloj;
  }

  public MascotaResponse registrar(MascotaRequest datos) {
    exigirLimiteDeMascotas();
    propietarios.retenerActivo(datos.propietarioId());
    Mascota nueva = new Mascota(datos.propietarioId());
    nueva.editar(
        datos.nombre().strip(),
        datos.especie(),
        opcional(datos.raza()),
        datos.sexo(),
        datos.fechaNacimiento(),
        datos.pesoKg(),
        opcional(datos.notas()));
    return MascotaFachada.aRespuesta(mascotas.saveAndFlush(nueva));
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public MascotaResponse consultar(long id) {
    return MascotaFachada.aRespuesta(buscar(id));
  }

  public MascotaResponse editar(long id, MascotaActualizacionRequest datos) {
    Mascota mascota = buscar(id);
    mascota.editar(
        datos.nombre().strip(),
        datos.especie(),
        opcional(datos.raza()),
        datos.sexo(),
        datos.fechaNacimiento(),
        datos.pesoKg(),
        opcional(datos.notas()));
    return MascotaFachada.aRespuesta(mascotas.saveAndFlush(mascota));
  }

  /** Baja lógica de una mascota; el propietario y sus demás mascotas no cambian (PRO-007). */
  public MascotaResponse darDeBaja(long id) {
    // El alta de una cita retiene al propietario: con este candado no se cruzan.
    propietarios.bloquear(buscar(id).getPropietarioId());
    citas.exigirNinguna(Set.of(id));
    mascotas.cambiarActivo(id, false, reloj.instant());
    return consultar(id);
  }

  public MascotaResponse reactivar(long id) {
    Mascota mascota = buscar(id);
    boolean inactiva = !mascota.isActivo();
    if (inactiva) {
      // Mismo orden que el alta: primero el candado de altas y después el del propietario.
      mascotas.bloquearAltas();
    }
    if (!propietarios.retenerSiActivo(mascota.getPropietarioId())) {
      throw new PropietarioInactivoException();
    }
    if (inactiva) {
      // Volver a activar cuenta para el límite igual que un alta (PLA-003).
      planes.exigirLimite(clinicaId(), "mascotas", mascotas.countByActivoTrue());
    }
    mascotas.cambiarActivo(id, true, reloj.instant());
    return consultar(id);
  }

  private void exigirLimiteDeMascotas() {
    mascotas.bloquearAltas();
    planes.exigirLimite(clinicaId(), "mascotas", mascotas.countByActivoTrue());
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  private Mascota buscar(long id) {
    return mascotas.findById(id).orElseThrow(MascotaNoEncontradaException::new);
  }

  /** Un opcional en blanco se guarda como ausente. */
  private static String opcional(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }
}
