package com.vetcat.catalogo.entity;

import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.MapKeyColumn;
import jakarta.persistence.Table;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/**
 * Plan del catálogo global ({@code catalogo.plan}, PLA-001).
 *
 * <p>Las funciones y los límites son datos, no código; el catálogo los edita y la verificación los
 * aplica. Un plan en uso no se borra: se marca inactivo.
 */
@Entity
@Table(schema = "catalogo", name = "plan")
public class Plan {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  private String nombre;

  private String descripcion;

  private boolean activo;

  @ElementCollection(fetch = FetchType.LAZY)
  @CollectionTable(
      schema = "catalogo",
      name = "plan_funcion",
      joinColumns = @JoinColumn(name = "plan_id"))
  @Column(name = "funcion")
  private Set<String> funciones = new HashSet<>();

  @ElementCollection(fetch = FetchType.LAZY)
  @CollectionTable(
      schema = "catalogo",
      name = "plan_limite",
      joinColumns = @JoinColumn(name = "plan_id"))
  @MapKeyColumn(name = "recurso")
  @Column(name = "maximo")
  private Map<String, Integer> limites = new HashMap<>();

  protected Plan() {}

  public Plan(
      String nombre,
      String descripcion,
      boolean activo,
      Set<String> funciones,
      Map<String, Integer> limites) {
    this.nombre = nombre;
    this.descripcion = descripcion;
    this.activo = activo;
    reemplazarFunciones(funciones);
    reemplazarLimites(limites);
  }

  /** Reemplaza todos los datos del plan. */
  public void editar(
      String nombre,
      String descripcion,
      boolean activo,
      Set<String> funciones,
      Map<String, Integer> limites) {
    this.nombre = nombre;
    this.descripcion = descripcion;
    this.activo = activo;
    reemplazarFunciones(funciones);
    reemplazarLimites(limites);
  }

  private void reemplazarFunciones(Set<String> nuevas) {
    funciones.clear();
    funciones.addAll(nuevas);
  }

  private void reemplazarLimites(Map<String, Integer> nuevos) {
    limites.clear();
    limites.putAll(nuevos);
  }

  public Long getId() {
    return id;
  }

  public String getNombre() {
    return nombre;
  }

  public String getDescripcion() {
    return descripcion;
  }

  public boolean isActivo() {
    return activo;
  }

  public Set<String> getFunciones() {
    return funciones;
  }

  public Map<String, Integer> getLimites() {
    return limites;
  }
}
