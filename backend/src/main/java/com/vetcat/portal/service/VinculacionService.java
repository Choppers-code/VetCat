package com.vetcat.portal.service;

import com.vetcat.catalogo.entity.CodigoVinculacion;
import com.vetcat.catalogo.entity.UsuarioClinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.catalogo.repository.CodigoVinculacionRepository;
import com.vetcat.catalogo.repository.UsuarioClinicaRepository;
import com.vetcat.planes.service.VerificadorDePlan;
import com.vetcat.portal.dto.CodigoVinculacionResponse;
import com.vetcat.portal.dto.VinculacionResponse;
import com.vetcat.portal.repository.VinculacionPortalRepository;
import com.vetcat.propietarios.service.PropietarioFachada;
import com.vetcat.tenancy.TenantContext;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Vincula una cuenta de cliente con una ficha de propietario (IDA-008).
 *
 * <p>El código vive en el catálogo y la vinculación en el esquema de la clínica: son dos unidades
 * de persistencia y no hay transacción entre ellas. Por eso el canje se hace en tres pasos seguros
 * de repetir, y la unicidad de la vinculación (un propietario, una cuenta) es lo que decide la
 * carrera entre dos canjes: el segundo no vincula nada.
 */
@Service
public class VinculacionService {

  static final String FUNCION = "portal_cliente";
  static final String ROL_CLIENTE = "cliente";
  static final Duration VIGENCIA = Duration.ofDays(2);

  private final CodigoVinculacionRepository codigos;
  private final UsuarioClinicaRepository membresias;
  private final ClinicaRepository clinicas;
  private final VinculacionPortalRepository vinculaciones;
  private final PropietarioFachada propietarios;
  private final VerificadorDePlan planes;
  private final Clock reloj;
  private final TransactionTemplate enCatalogo;
  private final TransactionTemplate enClinica;

  public VinculacionService(
      CodigoVinculacionRepository codigos,
      UsuarioClinicaRepository membresias,
      ClinicaRepository clinicas,
      VinculacionPortalRepository vinculaciones,
      PropietarioFachada propietarios,
      VerificadorDePlan planes,
      Clock reloj,
      @Qualifier("catalogoTransactionManager") PlatformTransactionManager catalogo,
      @Qualifier("tenantTransactionManager") PlatformTransactionManager clinica) {
    this.codigos = codigos;
    this.membresias = membresias;
    this.clinicas = clinicas;
    this.vinculaciones = vinculaciones;
    this.propietarios = propietarios;
    this.planes = planes;
    this.reloj = reloj;
    this.enCatalogo = new TransactionTemplate(catalogo);
    this.enClinica = new TransactionTemplate(clinica);
  }

  /**
   * Genera el código de una ficha de la clínica activa; el anterior que siguiera pendiente deja de
   * servir. El código en claro solo existe en esta respuesta.
   *
   * @throws com.vetcat.propietarios.service.PropietarioNoEncontradoException si no existe o está
   *     dado de baja
   * @throws PropietarioYaVinculadoException si la ficha ya tiene cuenta
   */
  public CodigoVinculacionResponse generar(long clinicaId, UUID actor, long propietarioId) {
    enClinica.executeWithoutResult(
        estado -> {
          propietarios.retenerActivo(propietarioId);
          if (vinculaciones.tieneCuenta(propietarioId)) {
            throw new PropietarioYaVinculadoException();
          }
        });

    String codigo = CodigosDeVinculacion.generar();
    Instant ahora = reloj.instant();
    Instant expira = ahora.plus(VIGENCIA);
    enCatalogo.executeWithoutResult(
        estado -> {
          codigos.caducarPendientes(clinicaId, propietarioId, ahora);
          codigos.save(
              new CodigoVinculacion(
                  clinicaId, propietarioId, CodigosDeVinculacion.resumen(codigo), actor, expira));
        });
    return new CodigoVinculacionResponse(CodigosDeVinculacion.paraMostrar(codigo), expira);
  }

  /**
   * Canjea el código con la cuenta del token de identidad.
   *
   * @throws CodigoInvalidoException si no existe, está usado o venció: los tres, con el mismo
   *     mensaje
   * @throws PropietarioYaVinculadoException si la ficha ya está vinculada a otra cuenta
   */
  public VinculacionResponse canjear(UUID cuenta, String escrito) {
    String resumen =
        CodigosDeVinculacion.normalizar(escrito)
            .map(CodigosDeVinculacion::resumen)
            .orElseThrow(CodigoInvalidoException::new);
    Instant ahora = reloj.instant();

    // Paso 1: el código debe estar vigente y su clínica debe tener la función.
    CodigoVinculacion codigo =
        enCatalogo
            .execute(estado -> codigos.vigentePorResumen(resumen, ahora))
            .orElseThrow(CodigoInvalidoException::new);
    long clinicaId = codigo.getClinicaId();
    planes.exigirFuncion(clinicaId, FUNCION);

    // Paso 2: la vinculación, en el esquema de esa clínica. Repetirla con la misma cuenta es
    // inocuo, así que un fallo del paso 3 se arregla reintentando.
    TenantContext.ejecutar(
        clinicaId,
        () ->
            enClinica.execute(
                estado -> {
                  if (!propietarios.retenerSiActivo(codigo.getPropietarioId())) {
                    throw new CodigoInvalidoException();
                  }
                  if (vinculaciones.vincularSiLibre(codigo.getPropietarioId(), cuenta) == 0
                      && !vinculaciones.estaVinculadoA(codigo.getPropietarioId(), cuenta)) {
                    throw new PropietarioYaVinculadoException();
                  }
                  return null;
                }));

    // Paso 3: el código se gasta y la cuenta entra a la clínica como cliente. La sentencia que lo
    // marca solo actúa una vez; quien llegue después no ve membresía nueva.
    enCatalogo.executeWithoutResult(
        estado -> {
          if (codigos.marcarUsado(codigo.getId(), cuenta, ahora) == 0) {
            throw new CodigoInvalidoException();
          }
          asegurarMembresia(cuenta, clinicaId);
        });

    String nombre =
        enCatalogo.execute(estado -> clinicas.findById(clinicaId).orElseThrow().getNombre());
    return new VinculacionResponse(clinicaId, nombre);
  }

  private void asegurarMembresia(UUID cuenta, long clinicaId) {
    List<UsuarioClinica> existentes =
        membresias.findByKeycloakIdAndClinicaIdAndRolIn(cuenta, clinicaId, List.of(ROL_CLIENTE));
    if (existentes.isEmpty()) {
      membresias.save(new UsuarioClinica(cuenta, clinicaId, ROL_CLIENTE));
    } else {
      existentes.forEach(fila -> fila.setEstado("ACTIVO"));
    }
  }
}
