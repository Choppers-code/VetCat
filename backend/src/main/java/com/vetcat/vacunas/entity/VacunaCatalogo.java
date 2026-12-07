package com.vetcat.vacunas.entity;

import com.vetcat.mascotas.entity.Especie;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

/** Vacuna configurable dentro del esquema de una clínica. */
@Entity
@Table(name = "vacuna_catalogo")
public class VacunaCatalogo {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(nullable = false, length = 120)
  private String nombre;

  @Column(nullable = false, length = 20)
  private String especie;

  @Column(name = "intervalo_dias", nullable = false)
  private int intervaloDias;

  @Column(nullable = false)
  private boolean activo;

  @Column(name = "concepto_id")
  private Long conceptoId;

  @Column(name = "actualizado_en", nullable = false)
  private Instant actualizadoEn;

  protected VacunaCatalogo() {}

  public VacunaCatalogo(
      String nombre, Especie especie, int intervaloDias, boolean activo, Long conceptoId) {
    actualizar(nombre, especie, intervaloDias, activo, conceptoId);
  }

  public void actualizar(
      String nombre, Especie especie, int intervaloDias, boolean activo, Long conceptoId) {
    this.nombre = nombre;
    this.especie = especie.name();
    this.intervaloDias = intervaloDias;
    this.activo = activo;
    this.conceptoId = conceptoId;
    this.actualizadoEn = Instant.now();
  }

  public Long getId() {
    return id;
  }

  public String getNombre() {
    return nombre;
  }

  public Especie getEspecie() {
    return Especie.valueOf(especie);
  }

  public int getIntervaloDias() {
    return intervaloDias;
  }

  public boolean isActivo() {
    return activo;
  }

  public Long getConceptoId() {
    return conceptoId;
  }
}
