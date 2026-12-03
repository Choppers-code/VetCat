package com.vetcat.catalogo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Código de vinculación del portal: solo se guarda su resumen (IDA-008). */
@Entity
@Table(schema = "catalogo", name = "codigo_vinculacion")
public class CodigoVinculacion {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "clinica_id", nullable = false, updatable = false)
  private Long clinicaId;

  @Column(name = "propietario_id", nullable = false, updatable = false)
  private Long propietarioId;

  @Column(name = "codigo_hash", nullable = false, updatable = false)
  private String codigoHash;

  @Column(name = "creado_por", nullable = false, updatable = false)
  private UUID creadoPor;

  @Column(name = "creado_en", insertable = false, updatable = false)
  private Instant creadoEn;

  @Column(name = "expira_en", nullable = false)
  private Instant expiraEn;

  /** Lo fija {@code marcarUsado}, con una sentencia que solo actúa una vez. */
  @Column(name = "usado_en", insertable = false, updatable = false)
  private Instant usadoEn;

  @Column(name = "usado_por", insertable = false, updatable = false)
  private UUID usadoPor;

  protected CodigoVinculacion() {}

  public CodigoVinculacion(
      Long clinicaId, Long propietarioId, String codigoHash, UUID creadoPor, Instant expiraEn) {
    this.clinicaId = clinicaId;
    this.propietarioId = propietarioId;
    this.codigoHash = codigoHash;
    this.creadoPor = creadoPor;
    this.expiraEn = expiraEn;
  }

  public Long getId() {
    return id;
  }

  public Long getClinicaId() {
    return clinicaId;
  }

  public Long getPropietarioId() {
    return propietarioId;
  }

  public Instant getExpiraEn() {
    return expiraEn;
  }
}
