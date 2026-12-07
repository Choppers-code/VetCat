package com.vetcat.facturacion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Turno de caja: se abre con un fondo y se cierra con el arqueo (FAC-009 y FAC-010). */
@Entity
@Table(name = "turno_caja")
public class TurnoCaja {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "abierto_en")
  private Instant abiertoEn;

  @Column(name = "abierto_por")
  private UUID abiertoPor;

  private BigDecimal fondo;

  @Column(name = "cerrado_en")
  private Instant cerradoEn;

  @Column(name = "cerrado_por")
  private UUID cerradoPor;

  private BigDecimal contado;

  private BigDecimal esperado;

  private BigDecimal diferencia;

  protected TurnoCaja() {}

  public TurnoCaja(UUID abiertoPor, BigDecimal fondo, Instant momento) {
    this.abiertoPor = abiertoPor;
    this.fondo = fondo;
    this.abiertoEn = momento;
  }

  /** Cierra el turno con el arqueo: lo contado frente a lo esperado (FAC-010). */
  public void cerrar(UUID cerradoPor, BigDecimal contado, BigDecimal esperado, Instant momento) {
    this.cerradoPor = cerradoPor;
    this.contado = contado;
    this.esperado = esperado;
    this.diferencia = contado.subtract(esperado);
    this.cerradoEn = momento;
  }

  public Long getId() {
    return id;
  }

  public Instant getAbiertoEn() {
    return abiertoEn;
  }

  public BigDecimal getFondo() {
    return fondo;
  }

  public Instant getCerradoEn() {
    return cerradoEn;
  }

  public BigDecimal getContado() {
    return contado;
  }

  public BigDecimal getEsperado() {
    return esperado;
  }

  public BigDecimal getDiferencia() {
    return diferencia;
  }
}
