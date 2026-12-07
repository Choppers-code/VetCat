package com.vetcat.facturacion.controller;

import com.vetcat.facturacion.dto.ConceptoRequest;
import com.vetcat.facturacion.dto.ConceptoResponse;
import com.vetcat.facturacion.service.ConceptosService;
import com.vetcat.planes.web.RequiereFuncion;
import com.vetcat.shared.Sobre;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Catálogo de conceptos de caja (FAC-001 y FAC-002). El administrador lo mantiene; recepción lo
 * consulta para armar tickets.
 */
@RestController
@RequestMapping("/api/v1/conceptos")
@PreAuthorize("hasRole('clinica_admin')")
@RequiereFuncion("ventas")
public class ConceptosController {

  private final ConceptosService conceptos;

  public ConceptosController(ConceptosService conceptos) {
    this.conceptos = conceptos;
  }

  @GetMapping
  @PreAuthorize("hasAnyRole('clinica_admin', 'recepcionista')")
  public Sobre<List<ConceptoResponse>> listar(
      @RequestParam(defaultValue = "false") boolean incluirInactivos) {
    return Sobre.ok(conceptos.listar(incluirInactivos));
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public Sobre<ConceptoResponse> crear(@Valid @RequestBody ConceptoRequest datos) {
    return Sobre.ok(conceptos.crear(datos));
  }

  @PutMapping("/{id}")
  public Sobre<ConceptoResponse> editar(
      @PathVariable long id, @Valid @RequestBody ConceptoRequest datos) {
    return Sobre.ok(conceptos.editar(id, datos));
  }
}
