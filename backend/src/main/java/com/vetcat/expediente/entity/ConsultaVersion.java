package com.vetcat.expediente.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Foto inmutable del contenido de una consulta: la base impide modificarla o borrarla. */
@Entity
@Table(name = "consulta_version")
public class ConsultaVersion {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "consulta_id", nullable = false, updatable = false)
  private Long consultaId;

  @Column(nullable = false, updatable = false)
  private int numero;

  @Column(name = "autor_keycloak_id", nullable = false, updatable = false)
  private UUID autorKeycloakId;

  @Column(name = "creada_en", insertable = false, updatable = false)
  private Instant creadaEn;

  @Column(updatable = false)
  private String motivo;

  @Column(name = "peso_kg", updatable = false)
  private BigDecimal pesoKg;

  @Column(name = "temperatura_c", updatable = false)
  private BigDecimal temperaturaC;

  @Column(updatable = false)
  private String anamnesis;

  @Column(updatable = false)
  private String exploracion;

  protected ConsultaVersion() {}

  public ConsultaVersion(
      Long consultaId,
      int numero,
      UUID autorKeycloakId,
      String motivo,
      BigDecimal pesoKg,
      BigDecimal temperaturaC,
      String anamnesis,
      String exploracion) {
    this.consultaId = consultaId;
    this.numero = numero;
    this.autorKeycloakId = autorKeycloakId;
    this.motivo = motivo;
    this.pesoKg = pesoKg;
    this.temperaturaC = temperaturaC;
    this.anamnesis = anamnesis;
    this.exploracion = exploracion;
  }

  public Long getId() {
    return id;
  }

  public Long getConsultaId() {
    return consultaId;
  }

  public int getNumero() {
    return numero;
  }

  public UUID getAutorKeycloakId() {
    return autorKeycloakId;
  }

  public Instant getCreadaEn() {
    return creadaEn;
  }

  public String getMotivo() {
    return motivo;
  }

  public BigDecimal getPesoKg() {
    return pesoKg;
  }

  public BigDecimal getTemperaturaC() {
    return temperaturaC;
  }

  public String getAnamnesis() {
    return anamnesis;
  }

  public String getExploracion() {
    return exploracion;
  }
}
