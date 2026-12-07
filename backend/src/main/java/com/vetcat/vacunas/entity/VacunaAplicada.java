package com.vetcat.vacunas.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;

/**
 * Cabecera de una aplicación de vacuna en la clínica activa. La foto vigente es la última fila de
 * {@link VacunaAplicadaVersion}; las anteriores se conservan y nunca se modifican.
 */
@Entity
@Table(name = "vacuna_aplicada")
public class VacunaAplicada {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "mascota_id", nullable = false, updatable = false)
  private Long mascotaId;

  @Column(name = "vacuna_id", nullable = false, updatable = false)
  private Long vacunaId;

  /**
   * Se fija al aplicar: editar el catálogo después no cambia esta aplicación ni sus correcciones.
   */
  @Column(name = "intervalo_dias", nullable = false, updatable = false)
  private int intervaloDias;

  @Column(name = "fecha_aplicacion", nullable = false)
  private LocalDate fechaAplicacion;

  @Column(name = "proxima_dosis_calculada", nullable = false)
  private LocalDate proximaDosisCalculada;

  @Column(name = "proxima_dosis", nullable = false)
  private LocalDate proximaDosis;

  @Column(name = "proxima_dosis_ajustada", nullable = false)
  private boolean proximaDosisAjustada;

  @Column(length = 100)
  private String lote;

  private String observaciones;

  @Column(name = "veterinario_id", nullable = false)
  private Long veterinarioId;

  @Column(nullable = false)
  private int version;

  @Column(name = "creada_en", insertable = false, updatable = false)
  private Instant creadaEn;

  @Column(name = "actualizada_en", nullable = false)
  private Instant actualizadaEn;

  protected VacunaAplicada() {}

  public VacunaAplicada(
      long mascotaId,
      long vacunaId,
      LocalDate fechaAplicacion,
      int intervaloDias,
      LocalDate proximaDosisCalculada,
      LocalDate proximaDosis,
      boolean proximaDosisAjustada,
      String lote,
      String observaciones,
      long veterinarioId,
      Instant ahora) {
    this.mascotaId = mascotaId;
    this.vacunaId = vacunaId;
    this.intervaloDias = intervaloDias;
    this.veterinarioId = veterinarioId;
    this.version = 1;
    this.actualizadaEn = ahora;
    actualizar(
        fechaAplicacion,
        proximaDosisCalculada,
        proximaDosis,
        proximaDosisAjustada,
        lote,
        observaciones);
  }

  /** La corrección reemplaza la foto vigente; las anteriores siguen en la tabla de versiones. */
  public void corregir(
      LocalDate fechaAplicacion,
      LocalDate proximaDosisCalculada,
      LocalDate proximaDosis,
      boolean proximaDosisAjustada,
      String lote,
      String observaciones,
      long veterinarioId,
      int version,
      Instant ahora) {
    this.veterinarioId = veterinarioId;
    this.version = version;
    this.actualizadaEn = ahora;
    actualizar(
        fechaAplicacion,
        proximaDosisCalculada,
        proximaDosis,
        proximaDosisAjustada,
        lote,
        observaciones);
  }

  private void actualizar(
      LocalDate fechaAplicacion,
      LocalDate proximaDosisCalculada,
      LocalDate proximaDosis,
      boolean proximaDosisAjustada,
      String lote,
      String observaciones) {
    this.fechaAplicacion = fechaAplicacion;
    this.proximaDosisCalculada = proximaDosisCalculada;
    this.proximaDosis = proximaDosis;
    this.proximaDosisAjustada = proximaDosisAjustada;
    this.lote = lote;
    this.observaciones = observaciones;
  }

  public Long getId() {
    return id;
  }

  public Long getMascotaId() {
    return mascotaId;
  }

  public Long getVacunaId() {
    return vacunaId;
  }

  public int getIntervaloDias() {
    return intervaloDias;
  }

  public LocalDate getFechaAplicacion() {
    return fechaAplicacion;
  }

  public LocalDate getProximaDosisCalculada() {
    return proximaDosisCalculada;
  }

  public LocalDate getProximaDosis() {
    return proximaDosis;
  }

  public boolean isProximaDosisAjustada() {
    return proximaDosisAjustada;
  }

  public String getLote() {
    return lote;
  }

  public String getObservaciones() {
    return observaciones;
  }

  public Long getVeterinarioId() {
    return veterinarioId;
  }

  public int getVersion() {
    return version;
  }
}
