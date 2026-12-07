package com.vetcat.facturacion.service;

import com.vetcat.facturacion.dto.ConceptoRequest;
import com.vetcat.facturacion.dto.ConceptoResponse;
import com.vetcat.facturacion.entity.Concepto;
import com.vetcat.facturacion.repository.ConceptoRepository;
import java.util.List;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Catálogo de conceptos de caja (FAC-001). */
@Service
public class ConceptosService {

  private final ConceptoRepository conceptos;

  public ConceptosService(ConceptoRepository conceptos) {
    this.conceptos = conceptos;
  }

  @Transactional(value = "tenantTransactionManager", readOnly = true)
  public List<ConceptoResponse> listar(boolean incluirInactivos) {
    List<Concepto> filas =
        incluirInactivos
            ? conceptos.findAllByOrderByNombreAsc()
            : conceptos.findByActivoTrueOrderByNombreAsc();
    return filas.stream().map(ConceptosService::aRespuesta).toList();
  }

  @Transactional("tenantTransactionManager")
  public ConceptoResponse crear(ConceptoRequest datos) {
    String nombre = datos.nombre().strip();
    conceptos
        .buscarPorNombre(nombre)
        .ifPresent(
            otro -> {
              throw new ConceptoDuplicadoException(nombre);
            });
    Concepto concepto =
        new Concepto(
            nombre, datos.tipo(), datos.precio(), datos.activo() == null || datos.activo());
    try {
      conceptos.saveAndFlush(concepto);
    } catch (DataIntegrityViolationException excepcion) {
      throw new ConceptoDuplicadoException(nombre);
    }
    return aRespuesta(concepto);
  }

  @Transactional("tenantTransactionManager")
  public ConceptoResponse editar(long id, ConceptoRequest datos) {
    Concepto concepto =
        conceptos.findById(id).orElseThrow(() -> new ConceptoNoEncontradoException());
    String nombre = datos.nombre().strip();
    conceptos
        .buscarPorNombre(nombre)
        .ifPresent(
            otro -> {
              if (!otro.getId().equals(id)) {
                throw new ConceptoDuplicadoException(nombre);
              }
            });
    boolean activo = datos.activo() == null ? concepto.isActivo() : datos.activo();
    concepto.editar(nombre, datos.tipo(), datos.precio(), activo);
    try {
      conceptos.saveAndFlush(concepto);
    } catch (DataIntegrityViolationException excepcion) {
      throw new ConceptoDuplicadoException(nombre);
    }
    return aRespuesta(concepto);
  }

  private static ConceptoResponse aRespuesta(Concepto concepto) {
    return new ConceptoResponse(
        concepto.getId(),
        concepto.getNombre(),
        concepto.getTipo(),
        concepto.getPrecio(),
        concepto.isActivo());
  }
}
