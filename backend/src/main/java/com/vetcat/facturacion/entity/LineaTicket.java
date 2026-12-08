package com.vetcat.facturacion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;

/** Línea de un ticket: copia el nombre y el precio del concepto al vender (FAC-003). */
@Entity
@Table(name = "linea_ticket")
public class LineaTicket {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "ticket_id")
  private Long ticketId;

  @Column(name = "concepto_id")
  private Long conceptoId;

  private String nombre;

  private int cantidad;

  @Column(name = "precio_unitario")
  private BigDecimal precioUnitario;

  private BigDecimal subtotal;

  protected LineaTicket() {}

  public LineaTicket(
      Long ticketId, Long conceptoId, String nombre, int cantidad, BigDecimal precioUnitario) {
    this.ticketId = ticketId;
    this.conceptoId = conceptoId;
    this.nombre = nombre;
    this.cantidad = cantidad;
    this.precioUnitario = precioUnitario;
    this.subtotal = precioUnitario.multiply(BigDecimal.valueOf(cantidad));
  }

  public Long getId() {
    return id;
  }

  public Long getTicketId() {
    return ticketId;
  }

  public String getNombre() {
    return nombre;
  }

  public Long getConceptoId() {
    return conceptoId;
  }

  public int getCantidad() {
    return cantidad;
  }

  public BigDecimal getPrecioUnitario() {
    return precioUnitario;
  }

  public BigDecimal getSubtotal() {
    return subtotal;
  }
}
