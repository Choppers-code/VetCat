package com.vetcat.inventario.service;

import com.vetcat.inventario.repository.InventarioRepository;
import java.util.Optional;
import org.springframework.stereotype.Service;

/** Proyección de existencias para los módulos que consultan el inventario de la clínica. */
@Service
public class InventarioFachada {

  private final InventarioRepository inventario;
  private final ConceptoInventario conceptos;

  public InventarioFachada(InventarioRepository inventario, ConceptoInventario conceptos) {
    this.inventario = inventario;
    this.conceptos = conceptos;
  }

  public Optional<Integer> existenciaDeProducto(long clinicaId, long conceptoId) {
    if (conceptos.tipoEnClinica(clinicaId, conceptoId).orElse(null)
        != ConceptoInventario.Tipo.PRODUCTO) {
      return Optional.empty();
    }
    if (!inventario.existeProducto(conceptoId)) {
      return Optional.empty();
    }
    return Optional.of(inventario.existenciaVigente(conceptoId));
  }
}
