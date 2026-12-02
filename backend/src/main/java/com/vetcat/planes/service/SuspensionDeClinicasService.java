package com.vetcat.planes.service;

import com.vetcat.catalogo.entity.Clinica;
import com.vetcat.catalogo.repository.ClinicaRepository;
import com.vetcat.planes.PlanesProperties;
import com.vetcat.plataforma.entity.AccionDePlataforma;
import com.vetcat.plataforma.service.AuditoriaService;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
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

  private final ClinicaRepository clinicas;
  private final PlanesProperties propiedades;
  private final AuditoriaService auditoria;
  private final Clock reloj;

  public SuspensionDeClinicasService(
      ClinicaRepository clinicas,
      PlanesProperties propiedades,
      AuditoriaService auditoria,
      Clock reloj) {
    this.clinicas = clinicas;
    this.propiedades = propiedades;
    this.auditoria = auditoria;
    this.reloj = reloj;
  }

  /** Suspende las clínicas vencidas fuera de gracia y devuelve cuántas cambió. */
  @Transactional("catalogoTransactionManager")
  public int suspenderVencidas() {
    LocalDate limite = LocalDate.now(reloj).minusDays(propiedades.diasDeGracia());
    List<Clinica> vencidas = clinicas.vencidasSegun(limite);
    for (Clinica clinica : vencidas) {
      clinica.setEstado("SUSPENDIDA");
      auditoria.registrar(
          AUTOR_SISTEMA,
          AccionDePlataforma.CAMBIO_ESTADO_CLINICA,
          clinica.getId(),
          "Suspensión automática: plan vencido y gracia agotada");
    }
    return vencidas.size();
  }
}
