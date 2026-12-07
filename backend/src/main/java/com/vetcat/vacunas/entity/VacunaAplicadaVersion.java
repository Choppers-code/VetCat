package com.vetcat.vacunas.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/** Foto inmutable de una aplicación: la base impide modificarla o borrarla (EXP-006). */
@Entity
@Table(name = "vacuna_aplicada_version")
public class VacunaAplicadaVersion {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "vacuna_aplicada_id", nullable = false, updatable = false)
  private Long vacunaAplicadaId;

  @Column(nullable = false, updatable = false)
  private int numero;

  @Column(name = "fecha_aplicacion", nullable = false, updatable = false)
  private LocalDate fechaAplicacion;

  @Column(name = "proxima_dosis_calculada", nullable = false, updatable = false)
  private LocalDate proximaDosisCalculada;

  @Column(name = "proxima_dosis", nullable = false, updatable = false)
  private LocalDate proximaDosis;

  @Column(name = "proxima_dosis_ajustada", nullable = false, updatable = false)
  private boolean proximaDosisAjustada;

  @Column(name = "intervalo_dias", nullable = false, updatable = false)
  private int intervaloDias;

  @Column(updatable = false)
  private String lote;

  @Column(updatable = false)
  private String observaciones;

  @Column(name = "veterinario_id", nullable = false, updatable = false)
  private Long veterinarioId;

  @Column(name = "autor_keycloak_id", nullable = false, updatable = false)
  private UUID autorKeycloakId;

  @Column(name = "creada_en", insertable = false, updatable = false)
  private Instant creadaEn;

  protected VacunaAplicadaVersion() {}

  private VacunaAplicadaVersion(
      Long vacunaAplicadaId,
      int numero,
      LocalDate fechaAplicacion,
      int intervaloDias,
      LocalDate proximaDosisCalculada,
      LocalDate proximaDosis,
      boolean proximaDosisAjustada,
      String lote,
      String observaciones,
      Long veterinarioId,
      UUID autorKeycloakId) {
    this.vacunaAplicadaId = vacunaAplicadaId;
    this.numero = numero;
    this.fechaAplicacion = fechaAplicacion;
    this.intervaloDias = intervaloDias;
    this.proximaDosisCalculada = proximaDosisCalculada;
    this.proximaDosis = proximaDosis;
    this.proximaDosisAjustada = proximaDosisAjustada;
    this.lote = lote;
    this.observaciones = observaciones;
    this.veterinarioId = veterinarioId;
    this.autorKeycloakId = autorKeycloakId;
  }

  /** Copia la foto vigente de la aplicación en la versión indicada. */
  public static VacunaAplicadaVersion de(VacunaAplicada aplicacion, int numero, UUID autor) {
    return new VacunaAplicadaVersion(
        aplicacion.getId(),
        numero,
        aplicacion.getFechaAplicacion(),
        aplicacion.getIntervaloDias(),
        aplicacion.getProximaDosisCalculada(),
        aplicacion.getProximaDosis(),
        aplicacion.isProximaDosisAjustada(),
        aplicacion.getLote(),
        aplicacion.getObservaciones(),
        aplicacion.getVeterinarioId(),
        autor);
  }
}
