package com.vetcat.catalogo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

/** Clínica de la plataforma (tabla global {@code catalogo.clinica}). */
@Entity
@Table(schema = "catalogo", name = "clinica")
public class Clinica {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  /** Esquema de la clínica: lo genera la base a partir del id; el cliente nunca lo envía. */
  @Column(insertable = false, updatable = false)
  private String esquema;

  private String nombre;

  @Column(name = "correo_contacto")
  private String correoContacto;

  @Column(name = "telefono_contacto")
  private String telefonoContacto;

  @Column(name = "zona_horaria")
  private String zonaHoraria;

  private String direccion;

  @Column(name = "horario_atencion")
  private String horarioAtencion;

  private byte[] logo;

  @Column(name = "logo_tipo")
  private String logoTipo;

  private String estado;

  @Column(name = "plan_id")
  private Long planId;

  @Column(name = "creada_en", insertable = false, updatable = false)
  private Instant creadaEn;

  protected Clinica() {}

  public Clinica(String nombre, String zonaHoraria) {
    this.nombre = nombre;
    this.zonaHoraria = zonaHoraria;
    this.estado = "ACTIVA";
  }

  public Long getId() {
    return id;
  }

  public String getEsquema() {
    return esquema;
  }

  public String getNombre() {
    return nombre;
  }

  public String getCorreoContacto() {
    return correoContacto;
  }

  public String getTelefonoContacto() {
    return telefonoContacto;
  }

  public String getZonaHoraria() {
    return zonaHoraria;
  }

  public String getEstado() {
    return estado;
  }

  public Long getPlanId() {
    return planId;
  }

  public void setPlanId(Long planId) {
    this.planId = planId;
  }

  public void setEstado(String estado) {
    this.estado = estado;
  }

  /**
   * Datos generales que edita el clinica_admin (CON-001). La zona horaria no está entre ellos: la
   * fija el super_admin (CLI-003).
   */
  public void editarDatosGenerales(
      String nombre, String direccion, String telefono, String correo, String horarioAtencion) {
    this.nombre = nombre;
    this.direccion = direccion;
    this.telefonoContacto = telefono;
    this.correoContacto = correo;
    this.horarioAtencion = horarioAtencion;
  }

  /**
   * Datos administrativos que edita el super_admin (CLI-003). No toca nada clínico y es el único
   * sitio donde la zona horaria cambia.
   */
  public void editarDatosAdministrativos(
      String nombre, String correoContacto, String telefonoContacto, String zonaHoraria) {
    this.nombre = nombre;
    this.correoContacto = correoContacto;
    this.telefonoContacto = telefonoContacto;
    this.zonaHoraria = zonaHoraria;
  }

  /** Logo vigente, o {@code null} si la clínica no tiene (CON-010). */
  public byte[] getLogo() {
    return logo == null ? null : logo.clone();
  }

  public String getLogoTipo() {
    return logoTipo;
  }

  /** Reemplaza el logo; el tipo debe ser `image/png` o `image/jpeg`. */
  public void cambiarLogo(String tipo, byte[] contenido) {
    this.logoTipo = tipo;
    this.logo = contenido.clone();
  }

  public void quitarLogo() {
    this.logoTipo = null;
    this.logo = null;
  }

  public String getDireccion() {
    return direccion;
  }

  public String getHorarioAtencion() {
    return horarioAtencion;
  }

  public Instant getCreadaEn() {
    return creadaEn;
  }
}
