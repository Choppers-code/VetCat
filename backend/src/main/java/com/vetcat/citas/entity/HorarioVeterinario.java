package com.vetcat.citas.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalTime;

/** Franja semanal del horario laboral de un veterinario (CON-006). */
@Entity
@Table(name = "horario_veterinario")
public class HorarioVeterinario {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "veterinario_id", nullable = false)
  private Long veterinarioId;

  @Column(name = "dia_semana", nullable = false)
  private Short diaSemana;

  @Column(nullable = false)
  private LocalTime inicio;

  @Column(nullable = false)
  private LocalTime fin;

  @Column(nullable = false)
  private boolean activo = true;

  @Column(name = "creado_en", insertable = false, updatable = false)
  private Instant creadoEn;

  @Column(name = "actualizado_en", insertable = false)
  private Instant actualizadoEn;

  protected HorarioVeterinario() {}

  public HorarioVeterinario(Long veterinarioId, Short diaSemana, LocalTime inicio, LocalTime fin) {
    this.veterinarioId = veterinarioId;
    this.diaSemana = diaSemana;
    this.inicio = inicio;
    this.fin = fin;
  }

  public Long getId() {
    return id;
  }

  public Long getVeterinarioId() {
    return veterinarioId;
  }

  public Short getDiaSemana() {
    return diaSemana;
  }

  public LocalTime getInicio() {
    return inicio;
  }

  public LocalTime getFin() {
    return fin;
  }

  public boolean isActivo() {
    return activo;
  }

  public void setActivo(boolean activo) {
    this.activo = activo;
  }

  public void actualizar(
      Long veterinarioId, Short diaSemana, LocalTime inicio, LocalTime fin, boolean activo) {
    this.veterinarioId = veterinarioId;
    this.diaSemana = diaSemana;
    this.inicio = inicio;
    this.fin = fin;
    this.activo = activo;
  }

  @PreUpdate
  void actualizarMarcaDeTiempo() {
    actualizadoEn = Instant.now();
  }
}
