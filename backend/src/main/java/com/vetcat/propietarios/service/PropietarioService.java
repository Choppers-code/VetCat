package com.vetcat.propietarios.service;

import com.vetcat.mascotas.dto.MascotaResponse;
import com.vetcat.mascotas.service.MascotaFachada;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.propietarios.dto.PropietarioRequest;
import com.vetcat.propietarios.dto.PropietarioResponse;
import com.vetcat.propietarios.entity.Propietario;
import com.vetcat.propietarios.repository.PropietarioRepository;
import com.vetcat.tenancy.TenantAusenteException;
import com.vetcat.tenancy.TenantContext;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Registro, edición y ficha de los propietarios de la clínica activa (PRO-001 y PRO-002). */
@Service
@Transactional("tenantTransactionManager")
public class PropietarioService {

  private final PropietarioRepository propietarios;
  private final MascotaFachada mascotas;
  private final VerificadorDePlan planes;

  public PropietarioService(
      PropietarioRepository propietarios, MascotaFachada mascotas, VerificadorDePlan planes) {
    this.propietarios = propietarios;
    this.mascotas = mascotas;
    this.planes = planes;
  }

  /**
   * Registra un propietario. El candado se toma también al confirmar, para que una alta sin
   * confirmar no pueda comprobar el teléfono mientras otra todavía no ha terminado de guardarlo.
   */
  public PropietarioResponse registrar(PropietarioRequest datos) {
    String direccion = opcional(datos.direccion());
    verificarDireccion(direccion);
    String telefono = datos.telefono().strip();
    propietarios.bloquearTelefono(telefono);
    if (!Boolean.TRUE.equals(datos.confirmarDuplicado())
        && propietarios.existeConTelefono(telefono)) {
      throw new TelefonoDuplicadoException();
    }
    Propietario nuevo =
        new Propietario(datos.nombre().strip(), telefono, opcional(datos.correo()), direccion);
    return aFicha(propietarios.saveAndFlush(nuevo));
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public PropietarioResponse consultar(long id) {
    return aFicha(buscar(id));
  }

  public PropietarioResponse editar(long id, PropietarioRequest datos) {
    Propietario propietario = buscar(id);
    String direccion;
    if (datos.direccion() == null) {
      // Ausente no es lo mismo que vacío: un PUT sin el campo conserva la dirección. La app
      // manda null porque el formulario todavía no expone el campo, y no debe borrarla.
      direccion = propietario.getDireccion();
    } else {
      direccion = opcional(datos.direccion());
      if (direccion != null) {
        verificarDireccion(direccion);
      }
    }
    String telefono = datos.telefono().strip();
    // Mismo candado que el alta: dos fichas no pueden pasar a la vez al mismo teléfono.
    propietarios.bloquearTelefono(telefono);
    if (!Boolean.TRUE.equals(datos.confirmarDuplicado())
        && propietarios.cambiaAlTelefonoDeOtro(id, telefono)) {
      throw new TelefonoDuplicadoException();
    }
    propietario.editar(datos.nombre().strip(), telefono, opcional(datos.correo()), direccion);
    return aFicha(propietarios.saveAndFlush(propietario));
  }

  private Propietario buscar(long id) {
    return propietarios.findById(id).orElseThrow(PropietarioNoEncontradoException::new);
  }

  private PropietarioResponse aFicha(Propietario propietario) {
    return aFicha(propietario, mascotas.activasDe(propietario.getId()), incluyeDireccion());
  }

  static PropietarioResponse aFicha(
      Propietario propietario, List<MascotaResponse> activas, boolean incluirDireccion) {
    return new PropietarioResponse(
        propietario.getId(),
        propietario.getNombre(),
        propietario.getTelefono(),
        propietario.getCorreo(),
        incluirDireccion ? propietario.getDireccion() : null,
        propietario.isActivo(),
        activas);
  }

  /** La dirección exige la función {@code visitas_domicilio} del plan (PRO-003, PLA-004). */
  private void verificarDireccion(String direccion) {
    if (direccion != null) {
      planes.exigirFuncion(clinicaId(), "visitas_domicilio");
    }
  }

  private boolean incluyeDireccion() {
    return planes.incluyeFuncion(clinicaId(), "visitas_domicilio");
  }

  private static long clinicaId() {
    return TenantContext.actual().orElseThrow(TenantAusenteException::new);
  }

  /** Un opcional en blanco se guarda como ausente. */
  private static String opcional(String valor) {
    return valor == null || valor.isBlank() ? null : valor.strip();
  }
}
