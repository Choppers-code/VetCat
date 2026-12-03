package com.vetcat.portal.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Cuenta de cliente vinculada a un propietario de la clínica activa (IDA-008). */
@Entity
@Table(name = "vinculacion_portal")
public class VinculacionPortal {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "propietario_id", nullable = false, updatable = false)
  private Long propietarioId;

  @Column(name = "keycloak_id", nullable = false, updatable = false)
  private UUID keycloakId;

  @Column(name = "vinculado_en", insertable = false, updatable = false)
  private Instant vinculadoEn;

  protected VinculacionPortal() {}

  public Long getId() {
    return id;
  }

  public Long getPropietarioId() {
    return propietarioId;
  }

  public UUID getKeycloakId() {
    return keycloakId;
  }
}
