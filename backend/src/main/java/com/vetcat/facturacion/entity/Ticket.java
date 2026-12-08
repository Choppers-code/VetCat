package com.vetcat.facturacion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * Ticket de venta interna (FAC-002). Nace en borrador y, al cobrarse, recibe folio y deja de
 * editarse.
 */
@Entity
@Table(name = "ticket")
public class Ticket {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  private Long folio;

  private String estado;

  private BigDecimal total;

  @Column(name = "creado_en", insertable = false, updatable = false)
  private Instant creadoEn;

  @Column(name = "emitido_en")
  private Instant emitidoEn;

  @Column(name = "cancelado_en")
  private Instant canceladoEn;

  @Column(name = "cancelado_por")
  private java.util.UUID canceladoPor;

  @Column(name = "motivo_cancelacion")
  private String motivoCancelacion;

  @Column(name = "propietario_id")
  private Long propietarioId;

  @Column(name = "consulta_id")
  private Long consultaId;

  @Column(name = "mascota_id")
  private Long mascotaId;

  /** Quién generó el borrador: recepción o la aplicación de una vacuna (VAC-006). */
  @Column(nullable = false, length = 20)
  private String origen = "RECEPCION";

  protected Ticket() {}

  public Ticket(BigDecimal total, String origen) {
    this.estado = "BORRADOR";
    this.total = total;
    this.origen = origen;
  }

  /** Total del borrador tras agregar sus líneas. */
  public void recalcularTotal(BigDecimal total) {
    this.total = total;
  }

  /** Enlaces opcionales del ticket (FAC-002); solo se tocan en borrador. */
  public void enlazar(Long propietarioId, Long consultaId, Long mascotaId) {
    this.propietarioId = propietarioId;
    this.consultaId = consultaId;
    this.mascotaId = mascotaId;
  }

  /** Emite el ticket con su folio (FAC-003). */
  public void emitir(long folio, Instant momento) {
    this.folio = folio;
    this.estado = "EMITIDO";
    this.emitidoEn = momento;
  }

  /**
   * Registra el cobro en efectivo sobre un ticket emitido (FAC-004).
   *
   * <p>El cobro es inmediato: la transacción pasa por EMITIDO y termina en PAGADO. No se persiste
   * el estado intermedio porque no hay apartados ni crédito; el CHECK de la base solo admite
   * PAGADO.
   */
  public void pagar() {
    this.estado = "PAGADO";
  }

  /**
   * Cancela un ticket cobrado; el folio se conserva y queda constancia de quién y por qué
   * (FAC-006).
   */
  public void cancelar(java.util.UUID actor, String motivo, Instant momento) {
    this.estado = "CANCELADO";
    this.canceladoEn = momento;
    this.canceladoPor = actor;
    this.motivoCancelacion = motivo;
  }

  public Instant getCanceladoEn() {
    return canceladoEn;
  }

  public String getMotivoCancelacion() {
    return motivoCancelacion;
  }

  public Long getId() {
    return id;
  }

  public Long getFolio() {
    return folio;
  }

  public String getEstado() {
    return estado;
  }

  public BigDecimal getTotal() {
    return total;
  }

  public Instant getEmitidoEn() {
    return emitidoEn;
  }

  public Instant getCreadoEn() {
    return creadoEn;
  }

  public Long getPropietarioId() {
    return propietarioId;
  }

  public Long getConsultaId() {
    return consultaId;
  }

  public Long getMascotaId() {
    return mascotaId;
  }

  public String getOrigen() {
    return origen;
  }
}
