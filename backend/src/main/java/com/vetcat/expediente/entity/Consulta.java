package com.vetcat.expediente.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * Cabecera de una consulta de la clínica activa. Su contenido vive en {@link ConsultaVersion}.
 *
 * <p>La base de datos solo admite pasar de {@code ABIERTA} a {@code CERRADA}; ninguna otra columna
 * cambia después del alta.
 */
@Entity
@Table(name = "consulta")
public class Consulta {

  public static final String ABIERTA = "ABIERTA";
  public static final String CERRADA = "CERRADA";

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "mascota_id", nullable = false, updatable = false)
  private Long mascotaId;

  @Column(name = "cita_id", updatable = false)
  private Long citaId;

  @Column(name = "veterinario_keycloak_id", nullable = false, updatable = false)
  private UUID veterinarioKeycloakId;

  @Column(nullable = false)
  private String estado = ABIERTA;

  @Column(name = "abierta_en", insertable = false, updatable = false)
  private Instant abiertaEn;

  @Column(name = "cerrada_en")
  private Instant cerradaEn;

  protected Consulta() {}

  public Consulta(Long mascotaId, Long citaId, UUID veterinarioKeycloakId) {
    this.mascotaId = mascotaId;
    this.citaId = citaId;
    this.veterinarioKeycloakId = veterinarioKeycloakId;
  }

  public void cerrar(Instant ahora) {
    this.estado = CERRADA;
    this.cerradaEn = ahora;
  }

  public boolean estaCerrada() {
    return CERRADA.equals(estado);
  }

  public Long getId() {
    return id;
  }

  public Long getMascotaId() {
    return mascotaId;
  }

  public Long getCitaId() {
    return citaId;
  }

  public UUID getVeterinarioKeycloakId() {
    return veterinarioKeycloakId;
  }

  public String getEstado() {
    return estado;
  }

  public Instant getAbiertaEn() {
    return abiertaEn;
  }

  public Instant getCerradaEn() {
    return cerradaEn;
  }
}
