package com.vetcat.catalogo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

/** Pago manual que extiende la vigencia del plan de una clínica (PLA-006). */
@Entity
@Table(schema = "catalogo", name = "pago_plan")
public class PagoPlan {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "clinica_id")
  private Long clinicaId;

  private Instant fecha;

  private BigDecimal monto;

  @Column(name = "periodo_desde")
  private LocalDate periodoDesde;

  @Column(name = "periodo_hasta")
  private LocalDate periodoHasta;

  private String autor;

  protected PagoPlan() {}

  public PagoPlan(
      Long clinicaId,
      Instant fecha,
      BigDecimal monto,
      LocalDate periodoDesde,
      LocalDate periodoHasta,
      String autor) {
    this.clinicaId = clinicaId;
    this.fecha = fecha;
    this.monto = monto;
    this.periodoDesde = periodoDesde;
    this.periodoHasta = periodoHasta;
    this.autor = autor;
  }

  public Long getId() {
    return id;
  }

  public Long getClinicaId() {
    return clinicaId;
  }

  public Instant getFecha() {
    return fecha;
  }

  public BigDecimal getMonto() {
    return monto;
  }

  public LocalDate getPeriodoDesde() {
    return periodoDesde;
  }

  public LocalDate getPeriodoHasta() {
    return periodoHasta;
  }

  public String getAutor() {
    return autor;
  }
}
