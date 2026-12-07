package com.vetcat.facturacion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;

/** Pago total en efectivo de un ticket, con lo recibido y el cambio (FAC-004). */
@Entity
@Table(name = "pago")
public class Pago {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "ticket_id")
  private Long ticketId;

  private BigDecimal recibido;

  private BigDecimal cambio;

  protected Pago() {}

  public Pago(Long ticketId, BigDecimal recibido, BigDecimal cambio) {
    this.ticketId = ticketId;
    this.recibido = recibido;
    this.cambio = cambio;
  }

  public BigDecimal getRecibido() {
    return recibido;
  }

  public BigDecimal getCambio() {
    return cambio;
  }
}
