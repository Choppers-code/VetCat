package com.vetcat.citas.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "bloqueo_agenda")
public class BloqueoAgenda {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "veterinario_id")
  private Long veterinarioId;

  @Column(name = "consultorio_id")
  private Long consultorioId;

  @Column(nullable = false)
  private Instant inicio;

  @Column(nullable = false)
  private Instant fin;

  @Column(nullable = false, columnDefinition = "text")
  private String motivo;

  @Column(nullable = false)
  private boolean activo = true;

  @Column(name = "creado_por")
  private Long creadoPor;

  @Column(name = "creado_en", insertable = false, updatable = false)
  private Instant creadoEn;

  protected BloqueoAgenda() {}

  public BloqueoAgenda(
      Long veterinarioId,
      Long consultorioId,
      Instant inicio,
      Instant fin,
      String motivo,
      Long creadoPor) {
    this.veterinarioId = veterinarioId;
    this.consultorioId = consultorioId;
    this.inicio = inicio;
    this.fin = fin;
    this.motivo = motivo;
    this.creadoPor = creadoPor;
  }

  public Long getId() {
    return id;
  }

  public Long getVeterinarioId() {
    return veterinarioId;
  }

  public Long getConsultorioId() {
    return consultorioId;
  }

  public Instant getInicio() {
    return inicio;
  }

  public Instant getFin() {
    return fin;
  }

  public String getMotivo() {
    return motivo;
  }

  public boolean isActivo() {
    return activo;
  }

  public Long getCreadoPor() {
    return creadoPor;
  }

  public Instant getCreadoEn() {
    return creadoEn;
  }

  public void desactivar() {
    activo = false;
  }
}
