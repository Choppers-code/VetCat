package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.planes.PlanesProperties;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import java.time.Clock;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Suspensión automática de las clínicas que llevan más días de gracia sin pagar (PLA-007).
 *
 * <p>Solo toca el estado de la clínica: no borra datos. Es idempotente, porque una clínica ya
 * suspendida deja de cumplir la condición.
 */
@Service
public class SuspensionDeClinicasService {

  /**
   * Autor de las acciones que no ejecuta una persona. El uuid nulo es el marcador explícito del
   * proceso automático; nunca es el identificador de un usuario de Keycloak.
   */
  static final UUID AUTOR_SISTEMA = new UUID(0L, 0L);

  private static final String ACTIVA = "ACTIVA";
  private static final String SUSPENDIDA = "SUSPENDIDA";

  private final ClinicaRepository clinicas;
  private final VigenciaDePlan vigencia;
  private final PlanesProperties propiedades;
  private final AuditoriaService auditoria;
  private final Clock reloj;

  public SuspensionDeClinicasService(
      ClinicaRepository clinicas,
      VigenciaDePlan vigencia,
      PlanesProperties propiedades,
      AuditoriaService auditoria,
      Clock reloj) {
    this.clinicas = clinicas;
    this.vigencia = vigencia;
    this.propiedades = propiedades;
    this.auditoria = auditoria;
    this.reloj = reloj;
  }

  /**
   * Suspende las clínicas vencidas fuera de gracia y devuelve cuántas cambió.
   *
   * <p>La lista de candidatas se lee sin bloqueo y puede quedar vieja, así que cada fila se bloquea
   * antes de mirarla y se reevalúan estado y vigencia con el bloqueo tomado. El orden es siempre
   * por id ascendente: la única ruta que bloquea varias filas no puede formar un ciclo con las que
   * bloquean una sola.
   */
  @Transactional("catalogoTransactionManager")
  public int suspenderVencidas() {
    LocalDate limite = LocalDate.now(reloj).minusDays(propiedades.diasDeGracia());
    int suspendidas = 0;
    for (Long clinicaId : clinicas.idsVencidasSegun(limite)) {
      Clinica clinica = clinicas.bloquearPorId(clinicaId).orElse(null);
      if (clinica == null || !ACTIVA.equals(clinica.getEstado())) {
        continue;
      }
      LocalDate hasta = vigencia.hasta(clinicaId);
      if (hasta == null || !hasta.isBefore(limite)) {
        continue;
      }
      clinica.setEstado(SUSPENDIDA);
      auditoria.registrar(
          AUTOR_SISTEMA,
          AccionDePlataforma.CAMBIO_ESTADO_CLINICA,
          clinicaId,
          "Suspensión automática: plan vencido y gracia agotada");
      suspendidas++;
    }
    return suspendidas;
  }
}
