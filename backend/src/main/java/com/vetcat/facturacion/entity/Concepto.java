package com.vetcat.facturacion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

/** Concepto del catálogo de caja: un servicio o un producto con su precio (FAC-001). */
@Entity
@Table(schema = "", name = "concepto")
public class Concepto {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  private String nombre;

  private String tipo;

  private BigDecimal precio;

  private boolean activo;

  @Column(name = "creado_en", insertable = false, updatable = false)
  private Instant creadoEn;

  @Column(name = "actualizado_en", insertable = false)
  private Instant actualizadoEn;

  protected Concepto() {}

  public Concepto(String nombre, String tipo, BigDecimal precio) {
    this(nombre, tipo, precio, true);
  }

  public Concepto(String nombre, String tipo, BigDecimal precio, boolean activo) {
    this.nombre = nombre;
    this.tipo = tipo;
    this.precio = precio;
    this.activo = activo;
  }

  /** Un concepto con ventas no se borra: se desactiva (FAC-001). */
  public void editar(String nombre, String tipo, BigDecimal precio, boolean activo) {
    this.nombre = nombre;
    this.tipo = tipo;
    this.precio = precio;
    this.activo = activo;
    this.actualizadoEn = Instant.now();
  }

  public Long getId() {
    return id;
  }

  public String getNombre() {
    return nombre;
  }

  public String getTipo() {
    return tipo;
  }

  public BigDecimal getPrecio() {
    return precio;
  }

  public boolean isActivo() {
    return activo;
  }
}
