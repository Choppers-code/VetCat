package com.vetcat.citas.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "solicitud_cancelacion_cita")
public class SolicitudCancelacionCita {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "cita_id", nullable = false)
  private Long citaId;

  @Column(name = "cliente_keycloak_id", nullable = false)
  private UUID clienteKeycloakId;

  @Column(nullable = false, columnDefinition = "text")
  private String motivo;

  @Column(nullable = false, length = 20)
  private String estado = "PENDIENTE";

  @Column(name = "resuelta_por")
  private Long resueltaPor;

  @Column(name = "motivo_resolucion", columnDefinition = "text")
  private String motivoResolucion;

  @Column(name = "creada_en", insertable = false, updatable = false)
  private Instant creadaEn;

  @Column(name = "resuelta_en")
  private Instant resueltaEn;

  protected SolicitudCancelacionCita() {}

  public SolicitudCancelacionCita(Long citaId, UUID clienteKeycloakId, String motivo) {
    this.citaId = citaId;
    this.clienteKeycloakId = clienteKeycloakId;
    this.motivo = motivo;
  }

  public boolean estaPendiente() {
    return "PENDIENTE".equals(estado);
  }

  public void resolver(String estado, Long resueltaPor, String motivoResolucion, Instant ahora) {
    if (estaPendiente()) {
      this.estado = estado;
      this.resueltaPor = resueltaPor;
      this.motivoResolucion = motivoResolucion;
      this.resueltaEn = ahora;
    }
  }

  public Long getId() {
    return id;
  }

  public Long getCitaId() {
    return citaId;
  }

  public UUID getClienteKeycloakId() {
    return clienteKeycloakId;
  }

  public String getEstado() {
    return estado;
  }

  public String getMotivo() {
    return motivo;
  }

  public Long getResueltaPor() {
    return resueltaPor;
  }

  public String getMotivoResolucion() {
    return motivoResolucion;
  }

  public Instant getCreadaEn() {
    return creadaEn;
  }

  public Instant getResueltaEn() {
    return resueltaEn;
  }
}
