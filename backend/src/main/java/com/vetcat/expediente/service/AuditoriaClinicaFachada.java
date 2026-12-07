package com.vetcat.expediente.service;

import com.vetcat.expediente.repository.AuditoriaRepository;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Puerta de auditoría clínica para los módulos que leen o cambian datos del expediente: la tabla es
 * de expediente y solo se inserta (RNF-AUD-002).
 */
@Service
@Transactional("tenantTransactionManager")
public class AuditoriaClinicaFachada {

  private final AuditoriaRepository auditoria;

  public AuditoriaClinicaFachada(AuditoriaRepository auditoria) {
    this.auditoria = auditoria;
  }

  /** Deja constancia de una acción del actor sobre una entidad de la clínica activa. */
  public void registrar(UUID actor, String accion, String entidad, long entidadId) {
    auditoria.registrar(actor, accion, entidad, entidadId);
  }
}
