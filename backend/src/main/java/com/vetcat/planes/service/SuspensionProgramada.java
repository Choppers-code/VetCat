package com.vetcat.planes.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Dispara la suspensión automática una vez al día (PLA-007). */
@Component
public class SuspensionProgramada {

  private static final Logger LOG = LoggerFactory.getLogger(SuspensionProgramada.class);

  private final SuspensionDeClinicasService suspension;

  public SuspensionProgramada(SuspensionDeClinicasService suspension) {
    this.suspension = suspension;
  }

  @Scheduled(cron = "${vetcat.planes.suspension-cron:0 30 3 * * *}")
  public void corre() {
    int suspendidas = suspension.suspenderVencidas();
    if (suspendidas > 0) {
      LOG.info("Suspensión automática: {} clínica(s) suspendida(s)", suspendidas);
    }
  }
}
